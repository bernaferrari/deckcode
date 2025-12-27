import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codex_acp/codex_acp.dart';
import 'package:uuid/uuid.dart';

/// Adapter for Claude Code CLI to ACP protocol
class ClaudeAdapter implements AcpAgentClient {
  final String command;
  final List<String> args;

  Process? _process;
  final _updateController = StreamController<Map<String, dynamic>>.broadcast();

  String? _sessionId;
  bool _initialized = false;

  // Track emitted text to avoid duplicates
  final Set<String> _emittedText = {};

  ClaudeAdapter({this.command = 'claude', this.args = const []});

  @override
  Stream<Map<String, dynamic>> get onUpdate => _updateController.stream;

  @override
  String? get sessionId => _sessionId;

  @override
  Map<String, dynamic>? get agentInfo => {
    'name': 'claude-code',
    'title': 'Claude Code',
    'version': '1.0.0',
  };

  @override
  Future<Map<String, dynamic>> initialize() async {
    _initialized = true;
    _sessionId = const Uuid().v4();

    return {
      'protocolVersion': 1,
      'agentCapabilities': {
        'promptCapabilities': {'image': true, 'embeddedContext': true},
      },
      'agentInfo': agentInfo,
    };
  }

  @override
  Future<String?> createSession({String? cwd}) async {
    return _sessionId;
  }

  @override
  Future<Map<String, dynamic>> prompt(
    String text, {
    List<Map<String, dynamic>>? images,
  }) async {
    if (!_initialized) throw StateError('Not initialized');

    // TODO: Support images in Claude CLI when flags are known
    if (images != null && images.isNotEmpty) {
      // print('Warning: Images are not yet supported for local Claude adapter');
    }

    final fullArgs = [
      '-p', text,
      '--output-format', 'stream-json',
      '--verbose', // Required for stream-json with -p
      '--dangerously-skip-permissions',

      // Inherit generic args
      ...args,
    ];

    // Wrap in 'script' to force PTY behavior on macOS
    // This ensures prompts and spinners are flushed immediately.
    final ptyArgs = [
      '-q',
      '/dev/null',
      command, // 'claude'
      ...fullArgs,
    ];

    try {
      _process = await Process.start(
        'script',
        ptyArgs,
        workingDirectory: Directory.current.path,
        environment: {'TERM': 'xterm-256color', 'FORCE_COLOR': '1'},
      );

      // Handle stdout (JSON + Prompts)
      _process!.stdout
          .transform(utf8.decoder)
          .listen((chunk) => _handleStreamChunk(chunk, isStderr: false));

      // Handle stderr (Spinners + Status)
      _process!.stderr
          .transform(utf8.decoder)
          .listen((chunk) => _handleStreamChunk(chunk, isStderr: true));

      final exitCode = await _process!.exitCode;

      if (exitCode != 0) {
        _emitError('Agent exited with code $exitCode');
      }

      return {'stopReason': 'end_turn'};
    } catch (e) {
      return {'stopReason': 'error', 'error': e.toString()};
    }
  }

  String _stdoutBuffer = '';
  String _stderrBuffer = '';

  void _handleStreamChunk(String chunk, {required bool isStderr}) {
    if (isStderr) {
      // For stderr, usually status updates.
      // Handle \r for spinners (replace line) and \n for new lines.
      // We process strictly character by character or split carefully to preserve \r behavior.
      _stderrBuffer += chunk;
      while (true) {
        final crIndex = _stderrBuffer.indexOf('\r');
        final lfIndex = _stderrBuffer.indexOf('\n');

        if (crIndex == -1 && lfIndex == -1) break; // Wait for more data

        // Find closest delimiter
        int index;
        if (crIndex != -1 && (lfIndex == -1 || crIndex < lfIndex)) {
          index = crIndex;
        } else {
          index = lfIndex!; // Must be present if above false
        }

        final line = _stderrBuffer.substring(0, index);
        _stderrBuffer = _stderrBuffer.substring(index + 1); // Skip delimiter

        _handleStderrLine(line);
      }
      return;
    }

    // STDOUT Handling
    _stdoutBuffer += chunk;
    while (true) {
      final index = _stdoutBuffer.indexOf('\n');
      if (index == -1) {
        // No newline yet.
        // If it's NOT JSON (doesn't start with {), it's likely a prompt (e.g. "Enter code: ")
        // We catch it early to prevent "thinking forever".
        if (_stdoutBuffer.isNotEmpty &&
            !_stdoutBuffer.trimLeft().startsWith('{')) {
          _emitContent(_stdoutBuffer);
          _stdoutBuffer = ''; // Consumed
        }
        break;
      }

      final line = _stdoutBuffer.substring(0, index);
      _stdoutBuffer = _stdoutBuffer.substring(index + 1);
      _handleStdoutLine(line);
    }
  }

  void _handleStdoutLine(String line) {
    if (line.trim().isEmpty) return;

    try {
      final json = jsonDecode(line);
      _parseClaudeOutput(json);
    } catch (_) {
      // Non-JSON output (Prompts, Info)
      _emitContent(line);
    }
  }

  void _handleStderrLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;

    // Filter noise
    if (trimmed.contains('cached credentials') ||
        trimmed.contains('Loaded cached') ||
        trimmed.contains('Using cached') ||
        trimmed.startsWith('Version:')) {
      return;
    }

    String emoji = 'ℹ️';
    String updateType = 'agent_status';

    if (trimmed.contains('ERROR') || trimmed.contains('error')) {
      emoji = '❌';
    } else if (trimmed.contains('Reconnecting')) {
      emoji = '🔄';
      updateType = 'agent_status_progress';
    } else if (trimmed.contains('ready')) {
      emoji = '✅';
    } else if (trimmed.contains('starting') || trimmed.contains('Starting')) {
      emoji = '⏳';
    } else if (trimmed.startsWith('---') || trimmed.contains('workdir:')) {
      emoji = '⚙️';
    }

    _emitUpdate(updateType, {'type': 'text', 'text': '$emoji $trimmed'});
  }

  void _parseClaudeOutput(dynamic json) {
    if (json is! Map<String, dynamic>) return;

    final type = json['type'] as String?;
    String? text;

    // Handle Claude stream-json format types
    if (type == 'message') {
      if (json['role'] == 'assistant') {
        text = json['content'] as String?;
      }
    } else if (type == 'tool_use') {
      _emitToolCall(json);
      return;
    } else if (type == 'tool_result') {
      _emitToolResult(json);
      return;
    } else if (type == 'content_block_delta') {
      // Streaming delta
      final delta = json['delta'] as Map<String, dynamic>?;
      if (delta != null && delta['type'] == 'text_delta') {
        text = delta['text'] as String?;
      }
    }

    // Fallback for older formats
    if (text == null) {
      if (json.containsKey('result')) {
        text = json['result']?['message']?['content'] as String?;
      }
    }

    if (text != null && text.isNotEmpty) {
      // De-duplication check for non-streaming blocks
      // For streaming deltas, we might need a different strategy,
      // but 'stream-json' usually gives full blocks or deltas.
      // If simple text, emit.
      _emitContent(text);
    }
  }

  void _emitToolCall(Map<String, dynamic> json) {
    final toolName = json['tool_name'] as String? ?? 'unknown';
    _updateController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'tool_call',
          'toolCallId': json['tool_id'] ?? '',
          'title': toolName,
          'status': 'running',
        },
      },
    });
  }

  void _emitToolResult(Map<String, dynamic> json) {
    final status = json['status'] == 'success' ? 'completed' : 'failed';
    _updateController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'tool_call_update',
          'toolCallId': json['tool_id'] ?? '',
          'title': 'Tool',
          'status': status,
        },
      },
    });
  }

  void _emitContent(String text) {
    // Removed de-duplication for streaming compatibility
    // if (_emittedText.contains(text)) return;
    // _emittedText.add(text);

    _emitUpdate('agent_message_chunk', {'type': 'text', 'text': text});
  }

  void _emitUpdate(String updateType, Map<String, dynamic> content) {
    _updateController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {'sessionUpdate': updateType, 'content': content},
      },
    });
  }

  void _emitError(String message) {
    _emitUpdate('agent_message_chunk', {'type': 'text', 'text': '❌ $message'});
  }

  @override
  Future<void> cancel() async {
    _process?.kill();
  }

  @override
  Future<void> close() async {
    _process?.kill();
    await _updateController.close();
  }

  @override
  Future<dynamic> sendRequest(String method, [dynamic params]) async {
    // Route known ACP methods to specific implementations
    if (method == 'initialize') {
      return initialize();
    } else if (method == 'session/new') {
      final cwd = params is Map ? params['cwd'] as String? : null;
      return createSession(cwd: cwd);
    } else if (method == 'session/prompt') {
      final promptStr =
          params is Map
              ? (params['prompt'] as List).first['text'] as String
              : params.toString();
      return prompt(promptStr);
    }

    throw UnimplementedError('Method $method not implemented in ClaudeAdapter');
  }

  @override
  Future<void> sendNotification(String method, [dynamic params]) async {
    if (method == 'session/cancel') {
      await cancel();
    }
    // Ignore other notifications for now
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
