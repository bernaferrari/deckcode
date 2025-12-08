import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:uuid/uuid.dart';

/// Faithful Dart port of zed-industries ACP adapters
///
/// Architecture (same as zed-industries/claude-code-acp):
/// 1. `runAcp()`: Sets up newline-delimited JSON stream on stdin/stdout
/// 2. `AcpAgentServer`: Listens for JSON-RPC requests, dispatches to agent
/// 3. `ClaudeCodeAgent`: Implements ACP Agent interface, wraps Claude SDK
///
/// Key differences from TypeScript version:
/// - Uses Process.start instead of SDK (Dart can't import npm packages)
/// - Translates between Claude CLI output and ACP protocol
///
/// See: https://github.com/zed-industries/claude-code-acp

/// ACP Agent Server - handles JSON-RPC over stdin/stdout
class AcpAgentServer {
  final AcpAgent agent;
  final _responseControllers = <String, Completer<dynamic>>{};

  AcpAgentServer(this.agent);

  /// Run the ACP server - listens on stdin, writes to stdout
  Future<void> run() async {
    // Redirect all logging to stderr (stdout is for ACP messages)
    // This matches the TypeScript adapter behavior

    final inputStream = stdin
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in inputStream) {
      if (line.trim().isEmpty) continue;

      try {
        final message = jsonDecode(line) as Map<String, dynamic>;
        await _handleMessage(message);
      } catch (e) {
        stderr.writeln('Error parsing message: $e');
      }
    }
  }

  Future<void> _handleMessage(Map<String, dynamic> message) async {
    final id = message['id'];
    final method = message['method'] as String?;
    final params = message['params'];

    // Handle response to our request
    if (id != null && method == null) {
      final completer = _responseControllers.remove(id.toString());
      if (completer != null) {
        if (message.containsKey('error')) {
          completer.completeError(message['error']);
        } else {
          completer.complete(message['result']);
        }
      }
      return;
    }

    // Handle incoming request
    if (method != null) {
      try {
        final result = await _dispatch(method, params);
        if (id != null) {
          _sendResponse(id, result);
        }
      } catch (e) {
        if (id != null) {
          _sendError(id, e.toString());
        }
      }
    }
  }

  Future<dynamic> _dispatch(String method, dynamic params) async {
    switch (method) {
      case 'initialize':
        return agent.initialize(params ?? {});
      case 'session/new':
        return agent.newSession(params ?? {});
      case 'session/prompt':
        return agent.prompt(params);
      case 'session/cancel':
        await agent.cancel(params);
        return null;
      case 'fs/read_text_file':
        return agent.readTextFile(params);
      case 'fs/write_text_file':
        return agent.writeTextFile(params);
      default:
        throw UnimplementedError('Method not implemented: $method');
    }
  }

  void _sendResponse(dynamic id, dynamic result) {
    final response = jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': result});
    stdout.writeln(response);
  }

  void _sendError(dynamic id, String message) {
    final response = jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'error': {'code': -32000, 'message': message},
    });
    stdout.writeln(response);
  }

  /// Send notification to client
  void sendNotification(String method, dynamic params) {
    final notification = jsonEncode({
      'jsonrpc': '2.0',
      'method': method,
      'params': params,
    });
    stdout.writeln(notification);
  }

  /// Send session update notification
  void sessionUpdate(String sessionId, Map<String, dynamic> update) {
    sendNotification('session/update', {
      'sessionId': sessionId,
      'update': update,
    });
  }

  /// Request permission from client
  Future<Map<String, dynamic>> requestPermission({
    required String sessionId,
    required Map<String, dynamic> toolCall,
    required List<Map<String, dynamic>> options,
  }) async {
    final id = const Uuid().v4();
    final completer = Completer<dynamic>();
    _responseControllers[id] = completer;

    final request = jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'method': 'session/request_permission',
      'params': {
        'sessionId': sessionId,
        'toolCall': toolCall,
        'options': options,
      },
    });
    stdout.writeln(request);

    return await completer.future as Map<String, dynamic>;
  }
}

/// Abstract ACP Agent interface
abstract class AcpAgent {
  Future<Map<String, dynamic>> initialize(Map<String, dynamic> params);
  Future<Map<String, dynamic>> newSession(Map<String, dynamic> params);
  Future<Map<String, dynamic>> prompt(Map<String, dynamic> params);
  Future<void> cancel(Map<String, dynamic> params);
  Future<Map<String, dynamic>> readTextFile(Map<String, dynamic> params);
  Future<Map<String, dynamic>> writeTextFile(Map<String, dynamic> params);
}

/// Claude Code Agent - wraps Claude CLI to speak ACP
class ClaudeCodeAgent implements AcpAgent {
  final AcpAgentServer server;
  final _sessions = <String, ClaudeSession>{};
  Map<String, dynamic>? _clientCapabilities;

  ClaudeCodeAgent(this.server);

  @override
  Future<Map<String, dynamic>> initialize(Map<String, dynamic> params) async {
    _clientCapabilities = params['clientCapabilities'] as Map<String, dynamic>?;

    // Check client capabilities for feature support
    final hasFs = _clientCapabilities?['fs'] != null;
    final hasTerminal = _clientCapabilities?['terminal'] == true;

    return {
      'protocolVersion': 1,
      'agentCapabilities': {
        'promptCapabilities': {'image': true, 'embeddedContext': true},
        // Indicate what we can do based on client caps
        'fsCapabilities': hasFs,
        'terminalCapabilities': hasTerminal,
      },
      'agentInfo': {
        'name': 'claude-code-dart',
        'title': 'Claude Code (Dart)',
        'version': '1.0.0',
      },
      'authMethods': [
        {
          'id': 'claude-login',
          'name': 'Log in with Claude Code',
          'description': 'Run `claude /login` in the terminal',
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> newSession(Map<String, dynamic> params) async {
    final sessionId = const Uuid().v4();
    final cwd = params['cwd'] as String? ?? Directory.current.path;

    _sessions[sessionId] = ClaudeSession(id: sessionId, cwd: cwd, agent: this);

    return {
      'sessionId': sessionId,
      'modes': {
        'currentModeId': 'default',
        'availableModes': [
          {
            'id': 'default',
            'name': 'Default',
            'description': 'Standard behavior',
          },
          {'id': 'plan', 'name': 'Plan Mode', 'description': 'Planning only'},
        ],
      },
    };
  }

  @override
  Future<Map<String, dynamic>> prompt(Map<String, dynamic> params) async {
    final sessionId = params['sessionId'] as String;
    final session = _sessions[sessionId];

    if (session == null) {
      throw StateError('Session not found: $sessionId');
    }

    // Extract text from prompt
    final promptContent = params['prompt'] as List<dynamic>;
    final text = promptContent
        .whereType<Map<String, dynamic>>()
        .where((c) => c['type'] == 'text')
        .map((c) => c['text'] as String)
        .join('\n');

    return session.runPrompt(text);
  }

  @override
  Future<void> cancel(Map<String, dynamic> params) async {
    final sessionId = params['sessionId'] as String;
    final session = _sessions[sessionId];
    session?.cancel();
  }

  @override
  Future<Map<String, dynamic>> readTextFile(Map<String, dynamic> params) async {
    final path = params['path'] as String;
    final file = File(path);
    if (await file.exists()) {
      return {'content': await file.readAsString()};
    }
    throw StateError('File not found: $path');
  }

  @override
  Future<Map<String, dynamic>> writeTextFile(
    Map<String, dynamic> params,
  ) async {
    final path = params['path'] as String;
    final content = params['content'] as String;
    await File(path).writeAsString(content);
    return {};
  }
}

/// Claude session - manages a single conversation
class ClaudeSession {
  final String id;
  final String cwd;
  final ClaudeCodeAgent agent;
  Process? _process;
  bool _cancelled = false;

  ClaudeSession({required this.id, required this.cwd, required this.agent});

  Future<Map<String, dynamic>> runPrompt(String text) async {
    _cancelled = false;

    // Run claude with print mode and stream-json output
    _process = await Process.start('claude', [
      '-p',
      text,
      '--output-format',
      'stream-json',
    ], workingDirectory: cwd);

    // Process streaming output
    final outputLines = _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in outputLines) {
      if (_cancelled) break;

      try {
        final json = jsonDecode(line) as Map<String, dynamic>;
        _processStreamEvent(json);
      } catch (_) {
        // Plain text output
        if (line.trim().isNotEmpty) {
          agent.server.sessionUpdate(id, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': line},
          });
        }
      }
    }

    // Process stderr
    _process!.stderr.transform(utf8.decoder).listen((data) {
      stderr.write(data);
    });

    final exitCode = await _process!.exitCode;

    if (_cancelled) {
      return {'stopReason': 'cancelled'};
    }

    if (exitCode != 0) {
      return {'stopReason': 'error'};
    }

    return {'stopReason': 'end_turn'};
  }

  void _processStreamEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;

    switch (type) {
      case 'content_block_start':
        final contentBlock = event['content_block'] as Map<String, dynamic>?;
        if (contentBlock != null) {
          _processContentBlock(contentBlock);
        }
        break;
      case 'content_block_delta':
        final delta = event['delta'] as Map<String, dynamic>?;
        if (delta != null) {
          _processContentDelta(delta);
        }
        break;
      case 'message_start':
      case 'message_delta':
      case 'message_stop':
      case 'content_block_stop':
        // No content
        break;
      default:
        // Check for result message
        if (event.containsKey('result')) {
          final result = event['result'] as Map<String, dynamic>?;
          final content = result?['message']?['content'] as String?;
          if (content != null) {
            agent.server.sessionUpdate(id, {
              'sessionUpdate': 'agent_message_chunk',
              'content': {'type': 'text', 'text': content},
            });
          }
        }
    }
  }

  void _processContentBlock(Map<String, dynamic> block) {
    final blockType = block['type'] as String?;

    switch (blockType) {
      case 'text':
        final text = block['text'] as String?;
        if (text != null && text.isNotEmpty) {
          agent.server.sessionUpdate(id, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': text},
          });
        }
        break;
      case 'thinking':
        final thinking = block['thinking'] as String?;
        if (thinking != null) {
          agent.server.sessionUpdate(id, {
            'sessionUpdate': 'agent_thought_chunk',
            'content': {'type': 'text', 'text': thinking},
          });
        }
        break;
      case 'tool_use':
        final toolId = block['id'] as String?;
        final toolName = block['name'] as String?;
        if (toolId != null && toolName != null) {
          agent.server.sessionUpdate(id, {
            'sessionUpdate': 'tool_call',
            'toolCallId': toolId,
            'title': toolName,
            'status': 'pending',
            'rawInput': block['input'],
          });
        }
        break;
    }
  }

  void _processContentDelta(Map<String, dynamic> delta) {
    final deltaType = delta['type'] as String?;

    switch (deltaType) {
      case 'text_delta':
        final text = delta['text'] as String?;
        if (text != null && text.isNotEmpty) {
          agent.server.sessionUpdate(id, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': text},
          });
        }
        break;
      case 'thinking_delta':
        final thinking = delta['thinking'] as String?;
        if (thinking != null) {
          agent.server.sessionUpdate(id, {
            'sessionUpdate': 'agent_thought_chunk',
            'content': {'type': 'text', 'text': thinking},
          });
        }
        break;
      case 'input_json_delta':
        // Tool input streaming - could be handled
        break;
    }
  }

  void cancel() {
    _cancelled = true;
    _process?.kill();
  }
}

/// Codex Agent - wraps Codex CLI to speak ACP
class CodexAgent implements AcpAgent {
  final AcpAgentServer server;
  final _sessions = <String, CodexSession>{};

  CodexAgent(this.server);

  @override
  Future<Map<String, dynamic>> initialize(Map<String, dynamic> params) async {
    return {
      'protocolVersion': 1,
      'agentCapabilities': {
        'promptCapabilities': {'image': false, 'embeddedContext': true},
      },
      'agentInfo': {
        'name': 'codex-dart',
        'title': 'Codex (Dart)',
        'version': '1.0.0',
      },
    };
  }

  @override
  Future<Map<String, dynamic>> newSession(Map<String, dynamic> params) async {
    final sessionId = const Uuid().v4();
    final cwd = params['cwd'] as String? ?? Directory.current.path;

    _sessions[sessionId] = CodexSession(id: sessionId, cwd: cwd, agent: this);

    return {'sessionId': sessionId};
  }

  @override
  Future<Map<String, dynamic>> prompt(Map<String, dynamic> params) async {
    final sessionId = params['sessionId'] as String;
    final session = _sessions[sessionId];

    if (session == null) {
      throw StateError('Session not found: $sessionId');
    }

    final promptContent = params['prompt'] as List<dynamic>;
    final text = promptContent
        .whereType<Map<String, dynamic>>()
        .where((c) => c['type'] == 'text')
        .map((c) => c['text'] as String)
        .join('\n');

    return session.runPrompt(text);
  }

  @override
  Future<void> cancel(Map<String, dynamic> params) async {
    final sessionId = params['sessionId'] as String;
    _sessions[sessionId]?.cancel();
  }

  @override
  Future<Map<String, dynamic>> readTextFile(Map<String, dynamic> params) async {
    final path = params['path'] as String;
    final file = File(path);
    if (await file.exists()) {
      return {'content': await file.readAsString()};
    }
    throw StateError('File not found: $path');
  }

  @override
  Future<Map<String, dynamic>> writeTextFile(
    Map<String, dynamic> params,
  ) async {
    final path = params['path'] as String;
    final content = params['content'] as String;
    await File(path).writeAsString(content);
    return {};
  }
}

/// Codex session
class CodexSession {
  final String id;
  final String cwd;
  final CodexAgent agent;
  Process? _process;
  bool _cancelled = false;

  CodexSession({required this.id, required this.cwd, required this.agent});

  Future<Map<String, dynamic>> runPrompt(String text) async {
    _cancelled = false;

    // Run codex with exec command
    _process = await Process.start('codex', [
      'exec',
      text,
    ], workingDirectory: cwd);

    // Collect output
    final outputBuffer = StringBuffer();

    await _process!.stdout.transform(utf8.decoder).forEach((data) {
      if (_cancelled) return;
      outputBuffer.write(data);

      // Try to parse as JSON lines
      for (final line in data.split('\n')) {
        if (line.trim().isEmpty) continue;
        try {
          final json = jsonDecode(line) as Map<String, dynamic>;
          _processOutput(json);
        } catch (_) {
          // Plain text
          agent.server.sessionUpdate(id, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': line},
          });
        }
      }
    });

    _process!.stderr.transform(utf8.decoder).listen((data) {
      stderr.write(data);
    });

    final exitCode = await _process!.exitCode;

    if (_cancelled) {
      return {'stopReason': 'cancelled'};
    }

    return {'stopReason': exitCode == 0 ? 'end_turn' : 'error'};
  }

  void _processOutput(Map<String, dynamic> json) {
    final content = json['content'] as String?;
    if (content != null) {
      agent.server.sessionUpdate(id, {
        'sessionUpdate': 'agent_message_chunk',
        'content': {'type': 'text', 'text': content},
      });
    }
  }

  void cancel() {
    _cancelled = true;
    _process?.kill();
  }
}

/// Gemini Agent - wraps Gemini CLI with native ACP support
class GeminiAgent implements AcpAgent {
  final AcpAgentServer server;
  Process? _geminiProcess;
  final _sessions = <String, String>{}; // sessionId -> cwd

  GeminiAgent(this.server);

  /// Start Gemini with --experimental-acp and proxy all messages
  Future<void> startGeminiProcess(String cwd) async {
    _geminiProcess = await Process.start('gemini', [
      '--experimental-acp',
    ], workingDirectory: cwd);

    // Forward Gemini's stdout to our stdout
    _geminiProcess!.stdout.transform(utf8.decoder).listen((data) {
      stdout.write(data);
    });

    // Forward stderr
    _geminiProcess!.stderr.transform(utf8.decoder).listen((data) {
      stderr.write(data);
    });
  }

  @override
  Future<Map<String, dynamic>> initialize(Map<String, dynamic> params) async {
    // For Gemini, we proxy directly since it has native ACP
    return {
      'protocolVersion': 1,
      'agentCapabilities': {
        'promptCapabilities': {'image': true, 'embeddedContext': true},
      },
      'agentInfo': {
        'name': 'gemini-cli',
        'title': 'Gemini CLI',
        'version': '1.0.0',
      },
    };
  }

  @override
  Future<Map<String, dynamic>> newSession(Map<String, dynamic> params) async {
    final sessionId = const Uuid().v4();
    final cwd = params['cwd'] as String? ?? Directory.current.path;
    _sessions[sessionId] = cwd;

    // Start Gemini process if not running
    if (_geminiProcess == null) {
      await startGeminiProcess(cwd);
    }

    return {'sessionId': sessionId};
  }

  @override
  Future<Map<String, dynamic>> prompt(Map<String, dynamic> params) async {
    // For Gemini with native ACP, we'd forward the request
    // But since we can't easily do bidirectional proxying in this architecture,
    // we fall back to CLI mode similar to Claude/Codex

    final sessionId = params['sessionId'] as String;
    final cwd = _sessions[sessionId] ?? Directory.current.path;

    final promptContent = params['prompt'] as List<dynamic>;
    final text = promptContent
        .whereType<Map<String, dynamic>>()
        .where((c) => c['type'] == 'text')
        .map((c) => c['text'] as String)
        .join('\n');

    final process = await Process.start('gemini', [
      text,
      '--output-format',
      'json',
    ], workingDirectory: cwd);

    await process.stdout.transform(utf8.decoder).forEach((data) {
      for (final line in data.split('\n')) {
        if (line.trim().isEmpty) continue;
        try {
          final json = jsonDecode(line);
          final response = json['response'] as String?;
          if (response != null) {
            server.sessionUpdate(sessionId, {
              'sessionUpdate': 'agent_message_chunk',
              'content': {'type': 'text', 'text': response},
            });
          }
        } catch (_) {
          server.sessionUpdate(sessionId, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': line},
          });
        }
      }
    });

    final exitCode = await process.exitCode;
    return {'stopReason': exitCode == 0 ? 'end_turn' : 'error'};
  }

  @override
  Future<void> cancel(Map<String, dynamic> params) async {
    _geminiProcess?.kill();
  }

  @override
  Future<Map<String, dynamic>> readTextFile(Map<String, dynamic> params) async {
    final path = params['path'] as String;
    return {'content': await File(path).readAsString()};
  }

  @override
  Future<Map<String, dynamic>> writeTextFile(
    Map<String, dynamic> params,
  ) async {
    await File(
      params['path'] as String,
    ).writeAsString(params['content'] as String);
    return {};
  }
}
