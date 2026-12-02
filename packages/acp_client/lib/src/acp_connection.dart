import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'acp_config.dart';
import 'acp_agent_client.dart';
import 'acp_local_handler.dart' show ShellEnvironment;

/// Answers the requests an ACP agent sends to its client.
///
/// Every method receives the raw `params` object from the agent and returns
/// the `result` object for the response. Throwing an [AcpError] sends it back
/// as a JSON-RPC error.
abstract class AcpClientHandler {
  Future<Map<String, dynamic>> requestPermission(Map<String, dynamic> params);
  Future<Map<String, dynamic>> readTextFile(Map<String, dynamic> params);
  Future<Map<String, dynamic>> writeTextFile(Map<String, dynamic> params);
  Future<Map<String, dynamic>> createTerminal(Map<String, dynamic> params);
  Future<Map<String, dynamic>> terminalOutput(Map<String, dynamic> params);
  Future<Map<String, dynamic>> waitForTerminalExit(Map<String, dynamic> params);
  Future<Map<String, dynamic>> killTerminal(Map<String, dynamic> params);
  Future<Map<String, dynamic>> releaseTerminal(Map<String, dynamic> params);

  /// Called when a prompt turn is cancelled, so pending prompts can settle.
  void cancelPending() {}

  /// Called when the connection closes.
  Future<void> dispose() async {}
}

class AcpError implements Exception {
  final int code;
  final String message;
  final Object? data;

  const AcpError(this.code, this.message, [this.data]);

  static const methodNotFound = -32601;
  static const invalidParams = -32602;
  static const internal = -32603;
  static const authRequired = -32000;
  static const resourceNotFound = -32002;

  factory AcpError.fromJson(Object? json) {
    if (json is Map) {
      return AcpError(
        (json['code'] as num?)?.toInt() ?? internal,
        json['message']?.toString() ?? 'Unknown error',
        json['data'],
      );
    }
    return AcpError(internal, json.toString());
  }

  Map<String, dynamic> toJson() => {
    'code': code,
    'message': message,
    if (data != null) 'data': data,
  };

  @override
  String toString() => message;
}

/// An ACP session mode, such as "ask" or "code".
class AcpMode {
  final String id;
  final String name;
  final String? description;

  const AcpMode({required this.id, required this.name, this.description});

  factory AcpMode.fromJson(Map<String, dynamic> json) => AcpMode(
    id: json['id'].toString(),
    name: json['name']?.toString() ?? json['id'].toString(),
    description: json['description'] as String?,
  );
}

/// A sign-in method an agent advertises from `initialize`.
class AcpAuthMethod {
  final String id;
  final String name;
  final String? description;

  /// `agent` (the agent runs its own flow) or `terminal` (interactive login).
  final String type;
  final List<String> args;
  final Map<String, String> env;

  const AcpAuthMethod({
    required this.id,
    required this.name,
    this.description,
    this.type = 'agent',
    this.args = const [],
    this.env = const {},
  });

  factory AcpAuthMethod.fromJson(Map<String, dynamic> json) => AcpAuthMethod(
    id: json['id'].toString(),
    name: json['name']?.toString() ?? json['id'].toString(),
    description: json['description'] as String?,
    type: json['type']?.toString() ?? 'agent',
    args:
        (json['args'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    env: (json['env'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? const {},
  );
}

/// Thrown by [AcpConnection.createSession] when the agent needs a sign-in
/// that the client must drive (for example an interactive terminal login).
class AcpAuthRequired implements Exception {
  final List<AcpAuthMethod> methods;
  final String message;

  const AcpAuthRequired(this.methods, this.message);

  @override
  String toString() => message;
}

/// A connection to any agent that speaks the Agent Client Protocol over
/// stdio: newline-delimited JSON-RPC 2.0 in both directions.
///
/// See https://agentclientprotocol.com/protocol/overview
class AcpConnection implements AcpAgentClient, AcpConfigurable {
  static const protocolVersion = 1;

  final String command;
  final List<String> args;
  final Map<String, String> env;
  final String? workingDirectory;
  final AcpClientHandler handler;
  final String clientName;
  final String clientVersion;

  Process? _process;
  Future<void>? _starting;
  Future<dynamic>? _promptResponse;
  bool _cancelling = false;
  bool _outputClosed = false;
  int _nextId = 0;
  final _pending = <int, Completer<dynamic>>{};
  // Notifications preceding an RPC response must reach the transcript first.
  final _updates = StreamController<Map<String, dynamic>>.broadcast(sync: true);
  final _stderr = <String>[];
  String _buffer = '';
  bool _closed = false;

  String? _sessionId;
  Map<String, dynamic> _initResult = const {};
  List<AcpMode> _modes = const [];
  String? _currentModeId;
  List<AcpConfigOption> _configOptions = const [];

  AcpConnection({
    required this.command,
    this.args = const [],
    this.env = const {},
    this.workingDirectory,
    required this.handler,
    this.clientName = 'deckcode',
    this.clientVersion = '1.0.0',
  });

  /// Every message is wrapped as `{method, params}`, matching the other
  /// adapters, so `session/update` handling is shared.
  @override
  Stream<Map<String, dynamic>> get onUpdate => _updates.stream;

  @override
  String? get sessionId => _sessionId;

  Map<String, dynamic> get agentInfo =>
      (_initResult['agentInfo'] as Map?)?.cast<String, dynamic>() ?? const {};

  Map<String, dynamic> get agentCapabilities =>
      (_initResult['agentCapabilities'] as Map?)?.cast<String, dynamic>() ??
      const {};

  bool get supportsImages =>
      (agentCapabilities['promptCapabilities'] as Map?)?['image'] == true;

  List<AcpAuthMethod> get authMethods => [
    for (final m in (_initResult['authMethods'] as List?) ?? const [])
      if (m is Map) AcpAuthMethod.fromJson(m.cast<String, dynamic>()),
  ];

  List<AcpMode> get modes => _modes;

  @override
  List<AcpConfigOption> get configOptions => _configOptions;
  String? get currentModeId => _currentModeId;

  /// The last lines the agent wrote to stderr, for error messages.
  String get recentStderr => _stderr.join('\n');

  bool get isRunning => _process != null && !_closed;

  /// Completes when the agent process exits on its own.
  Future<int>? get exitCode => _process?.exitCode;

  void _requireOpen() {
    if (_closed || _outputClosed) {
      throw const AcpError(AcpError.internal, 'Connection closed');
    }
  }

  Future<void> _start() async {
    _requireOpen();
    final shellEnv = await ShellEnvironment.resolve();
    final executable = await ShellEnvironment.which(command);
    if (executable == null) {
      throw AcpError(
        AcpError.internal,
        '`$command` was not found on your PATH',
      );
    }
    _requireOpen();
    final process = await Process.start(
      executable,
      args,
      workingDirectory: workingDirectory,
      environment: {...shellEnv, ...env},
      runInShell: Platform.isWindows,
    );

    if (_closed) {
      process.kill();
      _requireOpen();
    }
    _process = process;
    _process!.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(_onStdout, onDone: _onExit);
    _process!.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen((line) {
          if (line.trim().isEmpty) return;
          _stderr.add(line);
          if (_stderr.length > 40) _stderr.removeAt(0);
        });
    unawaited(
      _process!.exitCode.then((code) {
        if (_closed) return;
        _failPending(
          AcpError(
            AcpError.internal,
            'Agent exited with code $code'
            '${_stderr.isEmpty ? '' : ': ${_stderr.last}'}',
          ),
        );
      }),
    );
  }

  void _onExit() {
    _outputClosed = true;
    if (_closed) return;
    _failPending(const AcpError(AcpError.internal, 'Agent closed its output'));
  }

  void _failPending(AcpError error) {
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(error);
    }
    _pending.clear();
  }

  void _onStdout(String chunk) {
    _buffer += chunk;
    while (true) {
      final nl = _buffer.indexOf('\n');
      if (nl == -1) return;
      final line = _buffer.substring(0, nl).trim();
      _buffer = _buffer.substring(nl + 1);
      if (line.isEmpty) continue;
      try {
        final msg = jsonDecode(line);
        if (msg is Map<String, dynamic>) _dispatch(msg);
      } catch (_) {
        // Some agents log plain text on stdout before they start speaking
        // JSON-RPC; keep it for diagnostics.
        _stderr.add(line);
      }
    }
  }

  void _dispatch(Map<String, dynamic> msg) {
    final method = msg['method'] as String?;
    final hasId = msg.containsKey('id') && msg['id'] != null;

    if (method == null && hasId) {
      final id = (msg['id'] as num?)?.toInt();
      final completer = _pending.remove(id);
      if (completer == null) return;
      if (msg['error'] != null) {
        completer.completeError(AcpError.fromJson(msg['error']));
      } else {
        completer.complete(msg['result']);
      }
      return;
    }

    if (method != null && hasId) {
      _answer(msg['id'], method, msg['params']);
      return;
    }

    if (method != null) {
      if (_closed || (_cancelling && method == 'session/update')) return;
      if (method == 'session/update') {
        final update = (msg['params'] as Map?)?['update'];
        if (update is Map && update['sessionUpdate'] == 'current_mode_update') {
          _currentModeId = update['currentModeId']?.toString();
        }
        if (update is Map &&
            update['sessionUpdate'] == 'config_option_update') {
          _configOptions = AcpConfigOption.parseList(update['configOptions']);
        }
      }
      _updates.add({'method': method, 'params': msg['params']});
    }
  }

  Future<void> _answer(Object id, String method, Object? rawParams) async {
    final params = (rawParams as Map?)?.cast<String, dynamic>() ?? const {};
    try {
      final result = switch (method) {
        'session/request_permission' when _cancelling || _closed => const {
          'outcome': {'outcome': 'cancelled'},
        },
        'session/request_permission' => await handler.requestPermission(params),
        'fs/read_text_file' => await handler.readTextFile(params),
        'fs/write_text_file' => await handler.writeTextFile(params),
        'terminal/create' => await handler.createTerminal(params),
        'terminal/output' => await handler.terminalOutput(params),
        'terminal/wait_for_exit' => await handler.waitForTerminalExit(params),
        'terminal/kill' => await handler.killTerminal(params),
        'terminal/release' => await handler.releaseTerminal(params),
        _ => throw AcpError(
          AcpError.methodNotFound,
          'Method not supported by client: $method',
        ),
      };
      _write({'jsonrpc': '2.0', 'id': id, 'result': result});
    } on AcpError catch (e) {
      _write({'jsonrpc': '2.0', 'id': id, 'error': e.toJson()});
    } catch (e) {
      _write({
        'jsonrpc': '2.0',
        'id': id,
        'error': AcpError(AcpError.internal, e.toString()).toJson(),
      });
    }
  }

  void _write(Map<String, dynamic> message) {
    if (_closed || _process == null) return;
    _process!.stdin.writeln(jsonEncode(message));
  }

  @override
  Future<dynamic> sendRequest(String method, [dynamic params]) async {
    _requireOpen();
    if (_process == null) await (_starting ??= _start());
    _requireOpen();
    final id = _nextId++;
    final completer = Completer<dynamic>();
    _pending[id] = completer;
    _write({
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      if (params != null) 'params': params,
    });
    return completer.future;
  }

  @override
  Future<void> sendNotification(String method, [dynamic params]) async {
    _requireOpen();
    if (_process == null) await (_starting ??= _start());
    _requireOpen();
    _write({
      'jsonrpc': '2.0',
      'method': method,
      if (params != null) 'params': params,
    });
  }

  @override
  Future<Map<String, dynamic>> initialize() async {
    final result =
        await sendRequest('initialize', {
          'protocolVersion': protocolVersion,
          'clientCapabilities': {
            'fs': {'readTextFile': true, 'writeTextFile': true},
            'terminal': true,
          },
          'clientInfo': {
            'name': clientName,
            'title': 'Deckcode',
            'version': clientVersion,
          },
        }).timeout(
          const Duration(minutes: 3),
          onTimeout: () => throw AcpError(
            AcpError.internal,
            'Agent did not answer initialize'
            '${_stderr.isEmpty ? '' : ': ${_stderr.last}'}',
          ),
        );
    _initResult = (result as Map?)?.cast<String, dynamic>() ?? const {};
    return _initResult;
  }

  /// Opens a session. If the agent requires a sign-in it can run itself, this
  /// signs in and retries once; otherwise it throws [AcpAuthRequired].
  @override
  Future<String?> createSession({String? cwd}) =>
      _withAuthentication(() => _newSession(cwd));

  Future<T> _withAuthentication<T>(Future<T> Function() open) async {
    try {
      return await open();
    } on AcpError catch (e) {
      if (e.code != AcpError.authRequired) rethrow;
      final methods = authMethods;
      final agentMethod = methods.where((m) => m.type == 'agent').firstOrNull;
      if (agentMethod == null) {
        throw AcpAuthRequired(methods, e.message);
      }
      await authenticate(agentMethod.id);
      return open();
    }
  }

  /// Reopens saved agent state when this server supports session/load.
  Future<bool> restoreSession(String id, {required String cwd}) async {
    if ((_initResult['agentCapabilities'] as Map?)?['loadSession'] != true)
      return false;
    try {
      final result = await _withAuthentication(
        () => sendRequest('session/load', {
          'sessionId': id,
          'cwd': cwd,
          'mcpServers': const [],
        }),
      );
      _sessionId = id;
      _readSessionSettings(
        (result as Map?)?.cast<String, dynamic>() ?? const {},
      );
      return true;
    } on AcpError catch (error) {
      if (error.code == AcpError.resourceNotFound ||
          error.code == AcpError.methodNotFound ||
          error.code == AcpError.invalidParams)
        return false;
      rethrow;
    }
  }

  Future<String?> _newSession(String? cwd) async {
    final result = await sendRequest('session/new', {
      'cwd': cwd ?? workingDirectory ?? Directory.current.path,
      'mcpServers': const [],
    });
    final map = (result as Map?)?.cast<String, dynamic>() ?? const {};
    _sessionId = map['sessionId']?.toString();
    _readSessionSettings(map);
    return _sessionId;
  }

  void _readSessionSettings(Map<String, dynamic> map) {
    final modes = map['modes'];
    if (modes is Map) {
      _currentModeId = modes['currentModeId']?.toString();
      _modes = [
        for (final m in (modes['availableModes'] as List?) ?? const [])
          if (m is Map) AcpMode.fromJson(m.cast<String, dynamic>()),
      ];
    }
    _configOptions = AcpConfigOption.parseList(map['configOptions']);
    if (!_configOptions.any((o) => o.category == 'model')) {
      final legacy = AcpConfigOption.parseLegacyModels(map['models']);
      if (legacy != null) _configOptions = [legacy, ..._configOptions];
    }
  }

  Future<void> authenticate(String methodId) async {
    await sendRequest('authenticate', {'methodId': methodId});
  }

  Future<void> setMode(String modeId) async {
    if (_sessionId == null) return;
    await sendRequest('session/set_mode', {
      'sessionId': _sessionId,
      'modeId': modeId,
    });
    _currentModeId = modeId;
  }

  @override
  Future<void> setConfigOption(String id, String value) async {
    if (_sessionId == null) return;
    final option = _configOptions.where((o) => o.id == id).firstOrNull;
    if (option == null) return;
    if (option.legacyModel) {
      await sendRequest('session/set_model', {
        'sessionId': _sessionId,
        'modelId': value,
      });
      _configOptions = [
        for (final o in _configOptions) o.id == id ? o.withValue(value) : o,
      ];
      return;
    }
    final result = await sendRequest('session/set_config_option', {
      'sessionId': _sessionId,
      'configId': id,
      'value': value,
    });
    final updated = AcpConfigOption.parseList(
      (result as Map?)?['configOptions'],
    );
    _configOptions = updated.isNotEmpty
        ? updated
        : [for (final o in _configOptions) o.id == id ? o.withValue(value) : o];
  }

  @override
  Future<Map<String, dynamic>> prompt(
    String text, {
    List<Map<String, dynamic>>? images,
  }) async {
    if (_sessionId == null) {
      throw const AcpError(AcpError.internal, 'No session; call createSession');
    }
    if (_promptResponse != null) {
      throw const AcpError(AcpError.internal, 'A turn is already running');
    }
    final response = sendRequest('session/prompt', {
      'sessionId': _sessionId,
      'prompt': [
        {'type': 'text', 'text': text},
        if (supportsImages)
          for (final image in images ?? const <Map<String, dynamic>>[])
            {
              'type': 'image',
              'data': image['data'] ?? image['image'],
              'mimeType': image['mimeType'] ?? 'image/png',
            },
      ],
    });
    _promptResponse = response;
    try {
      final result = await response;
      return (result as Map?)?.cast<String, dynamic>() ??
          const {'stopReason': 'end_turn'};
    } finally {
      _promptResponse = null;
    }
  }

  @override
  Future<void> cancel() async {
    final response = _promptResponse;
    if (response == null) return;
    _cancelling = true;
    try {
      handler.cancelPending();
      await sendNotification('session/cancel', {'sessionId': _sessionId});
      // ACP signals that cancellation finished through the original prompt
      // response. Starting the next turn earlier can mix their transcripts.
      await response
          .then<void>((_) {}, onError: (Object _) {})
          .timeout(const Duration(seconds: 5));
    } finally {
      _cancelling = false;
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _failPending(const AcpError(AcpError.internal, 'Connection closed'));
    await handler.dispose();
    try {
      await _process?.stdin.close();
    } catch (_) {}
    _process?.kill();
    await _updates.close();
  }
}
