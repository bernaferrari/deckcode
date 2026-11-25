import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'acp_connection.dart';

/// The user's login-shell environment.
///
/// Apps started from Finder or the Dock inherit a minimal PATH, so tools
/// installed with Homebrew, nvm or npm (`npx`, `node`, `codex`, ...) are not
/// found unless we ask the login shell for its PATH.
class ShellEnvironment {
  static Map<String, String>? _cached;

  static Future<Map<String, String>> resolve() async {
    if (_cached != null) return _cached!;
    final env = Map<String, String>.of(Platform.environment);
    if (!Platform.isWindows) {
      try {
        final shell = env['SHELL'] ?? '/bin/zsh';
        const marker = '__DECKCODE_PATH__';
        final result = await Process.run(shell, [
          '-ilc',
          'printf "$marker%s$marker" "\$PATH"',
        ]).timeout(const Duration(seconds: 8));
        final out = result.stdout.toString();
        final start = out.indexOf(marker);
        final end = out.lastIndexOf(marker);
        if (start != -1 && end > start) {
          final path = out.substring(start + marker.length, end).trim();
          if (path.isNotEmpty) env['PATH'] = path;
        }
      } catch (_) {
        // Fall back to the inherited environment.
      }
    }
    return _cached = env;
  }

  /// Finds [executable] on the resolved PATH.
  static Future<String?> which(String executable) async {
    if (executable.contains('/')) {
      return File(executable).existsSync() ? executable : null;
    }
    final env = await resolve();
    final sep = Platform.isWindows ? ';' : ':';
    for (final dir in (env['PATH'] ?? '').split(sep)) {
      if (dir.isEmpty) continue;
      final candidate = '$dir${Platform.pathSeparator}$executable';
      if (File(candidate).existsSync()) return candidate;
      if (Platform.isWindows) {
        for (final ext in const ['.exe', '.cmd', '.bat']) {
          if (File('$candidate$ext').existsSync()) return '$candidate$ext';
        }
      }
    }
    return null;
  }
}

class _Terminal {
  final Process process;
  final int? byteLimit;
  final _output = StringBuffer();
  bool truncated = false;
  int? exitCode;
  String? signal;
  final exited = Completer<void>();

  _Terminal(this.process, this.byteLimit) {
    process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(_append);
    process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(_append);
    process.exitCode.then((code) {
      exitCode = code;
      if (!exited.isCompleted) exited.complete();
    });
  }

  void _append(String chunk) {
    _output.write(chunk);
    final limit = byteLimit;
    if (limit != null && _output.length > limit) {
      final text = _output.toString();
      _output
        ..clear()
        ..write(text.substring(text.length - limit));
      truncated = true;
    }
  }

  Map<String, dynamic> get exitStatus => {
    'exitCode': exitCode,
    'signal': signal,
  };

  Map<String, dynamic> get snapshot => {
    'output': _output.toString(),
    'truncated': truncated,
    if (exited.isCompleted) 'exitStatus': exitStatus,
  };
}

/// Serves an agent's file and terminal requests from the local machine, and
/// delegates permission prompts to the app through [onPermission].
class LocalAcpClientHandler extends AcpClientHandler {
  /// Shows the request to the user and resolves with the chosen `optionId`,
  /// or `null` if the prompt was dismissed or the turn was cancelled.
  final Future<String?> Function(Map<String, dynamic> params) onPermission;

  /// Called after the agent writes a file, so the app can refresh views.
  final void Function(String path)? onFileWritten;

  final String workingDirectory;

  final _terminals = <String, _Terminal>{};
  final _openPrompts = <Completer<String?>>{};
  int _nextTerminal = 0;

  LocalAcpClientHandler({
    required this.onPermission,
    required this.workingDirectory,
    this.onFileWritten,
  });

  @override
  Future<Map<String, dynamic>> requestPermission(
    Map<String, dynamic> params,
  ) async {
    final completer = Completer<String?>();
    _openPrompts.add(completer);
    onPermission(params).then(
      (v) {
        if (!completer.isCompleted) completer.complete(v);
      },
      onError: (_) {
        if (!completer.isCompleted) completer.complete(null);
      },
    );
    final optionId = await completer.future;
    _openPrompts.remove(completer);
    if (optionId == null) {
      return {
        'outcome': {'outcome': 'cancelled'},
      };
    }
    return {
      'outcome': {'outcome': 'selected', 'optionId': optionId},
    };
  }

  @override
  void cancelPending() {
    for (final c in _openPrompts) {
      if (!c.isCompleted) c.complete(null);
    }
    _openPrompts.clear();
  }

  String _resolve(Object? path) {
    final p = path?.toString() ?? '';
    if (p.isEmpty) {
      throw const AcpError(AcpError.invalidParams, 'Missing path');
    }
    return p.startsWith('/') ? p : '$workingDirectory/$p';
  }

  @override
  Future<Map<String, dynamic>> readTextFile(Map<String, dynamic> params) async {
    final file = File(_resolve(params['path']));
    if (!file.existsSync()) {
      throw AcpError(
        AcpError.resourceNotFound,
        'File not found: ${params['path']}',
      );
    }
    var content = await file.readAsString();
    final line = (params['line'] as num?)?.toInt();
    final limit = (params['limit'] as num?)?.toInt();
    if (line != null || limit != null) {
      final lines = const LineSplitter().convert(content);
      final start = ((line ?? 1) - 1).clamp(0, lines.length);
      final end = limit == null
          ? lines.length
          : (start + limit).clamp(start, lines.length);
      content = lines.sublist(start, end).join('\n');
    }
    return {'content': content};
  }

  @override
  Future<Map<String, dynamic>> writeTextFile(
    Map<String, dynamic> params,
  ) async {
    final path = _resolve(params['path']);
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(params['content']?.toString() ?? '');
    onFileWritten?.call(path);
    return const {};
  }

  @override
  Future<Map<String, dynamic>> createTerminal(
    Map<String, dynamic> params,
  ) async {
    final command = params['command']?.toString();
    if (command == null || command.isEmpty) {
      throw const AcpError(AcpError.invalidParams, 'Missing command');
    }
    final args = [
      for (final a in (params['args'] as List?) ?? const []) a.toString(),
    ];
    final env = await ShellEnvironment.resolve();
    final extraEnv = <String, String>{
      for (final e in (params['env'] as List?) ?? const [])
        if (e is Map) '${e['name']}': '${e['value']}',
    };
    final cwd = params['cwd']?.toString() ?? workingDirectory;

    // Agents pass either a program with args or a whole shell line.
    final process = args.isEmpty && command.contains(' ')
        ? await Process.start(
            env['SHELL'] ?? '/bin/sh',
            ['-c', command],
            workingDirectory: cwd,
            environment: {...env, ...extraEnv},
          )
        : await Process.start(
            command,
            args,
            workingDirectory: cwd,
            environment: {...env, ...extraEnv},
            runInShell: Platform.isWindows,
          );

    final id = 'term_${_nextTerminal++}';
    _terminals[id] = _Terminal(
      process,
      (params['outputByteLimit'] as num?)?.toInt(),
    );
    return {'terminalId': id};
  }

  _Terminal _terminal(Map<String, dynamic> params) {
    final t = _terminals[params['terminalId']];
    if (t == null) {
      throw AcpError(
        AcpError.resourceNotFound,
        'Unknown terminal ${params['terminalId']}',
      );
    }
    return t;
  }

  @override
  Future<Map<String, dynamic>> terminalOutput(
    Map<String, dynamic> params,
  ) async => _terminal(params).snapshot;

  @override
  Future<Map<String, dynamic>> waitForTerminalExit(
    Map<String, dynamic> params,
  ) async {
    final t = _terminal(params);
    await t.exited.future;
    return t.exitStatus;
  }

  @override
  Future<Map<String, dynamic>> killTerminal(Map<String, dynamic> params) async {
    final t = _terminal(params);
    t.signal = 'SIGTERM';
    t.process.kill();
    return const {};
  }

  @override
  Future<Map<String, dynamic>> releaseTerminal(
    Map<String, dynamic> params,
  ) async {
    final t = _terminals.remove(params['terminalId']);
    if (t != null && !t.exited.isCompleted) t.process.kill();
    return const {};
  }

  /// Current output of a terminal the agent created, for embedding in the UI.
  String? terminalText(String terminalId) =>
      _terminals[terminalId]?._output.toString();

  @override
  Future<void> dispose() async {
    cancelPending();
    for (final t in _terminals.values) {
      if (!t.exited.isCompleted) t.process.kill();
    }
    _terminals.clear();
  }
}
