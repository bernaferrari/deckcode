import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'acp_transport.dart';
import 'acp_agent_client.dart';
import 'agent_config.dart';
import 'package:uuid/uuid.dart';

/// Dart-based ACP adapter that wraps agent CLIs
///
/// Similar to zed-industries/codex-acp and claude-code-acp,
/// this adapter translates between ACP protocol and agent CLIs.
///
/// How it works:
/// 1. Spawns agent CLI process with appropriate flags
/// 2. Translates ACP session/prompt to CLI input
/// 3. Parses CLI output and sends as ACP session/update notifications
class AgentAdapter implements AcpAgentClient {
  final String agentCommand;
  final List<String> agentArgs;
  final AgentProtocol protocol;

  Process? _process;
  final _messageController = StreamController<Map<String, dynamic>>.broadcast();

  String? _sessionId;
  String? _cwd;
  bool _initialized = false;

  AgentAdapter({
    required this.agentCommand,
    required this.agentArgs,
    this.protocol = AgentProtocol.acp,
  });

  @override
  Stream<Map<String, dynamic>> get onUpdate => _messageController.stream;

  @override
  String? get sessionId => _sessionId;

  /// Initialize the adapter (spawn the agent process)
  Future<Map<String, dynamic>> initialize() async {
    _initialized = true;
    _sessionId = const Uuid().v4();

    // Return ACP-compatible initialize response
    return {
      'protocolVersion': 1,
      'agentCapabilities': {
        'promptCapabilities': {'image': true, 'embeddedContext': true},
      },
      'agentInfo': {
        'name': agentCommand,
        'title': _getAgentTitle(agentCommand),
        'version': '1.0.0',
      },
    };
  }

  String _getAgentTitle(String command) {
    switch (command) {
      case 'claude':
        return 'Claude Code';
      case 'codex':
        return 'Codex';
      case 'gemini':
        return 'Gemini CLI';
      default:
        return command;
    }
  }

  /// Create a new session
  Future<String> createSession({String? cwd}) async {
    _cwd = cwd ?? Directory.current.path;
    return _sessionId!;
  }

  /// Send a prompt to the agent and stream responses
  Future<Map<String, dynamic>> prompt(
    String text, {
    List<Map<String, dynamic>>? images,
  }) async {
    _emittedText.clear();
    if (!_initialized) {
      throw StateError('Adapter not initialized');
    }

    // Build command based on agent type
    List<String> fullArgs;

    if (agentCommand == 'claude') {
      // Claude Code: use print mode with stream-json output
      fullArgs = [
        '-p',
        text,
        '--output-format',
        'stream-json',
        '--dangerously-skip-permissions',
      ];
    } else if (agentCommand == 'codex') {
      // Codex: use exec subcommand
      fullArgs = ['exec', text];
    } else if (agentCommand == 'gemini') {
      // Gemini: use positional prompt with json output
      fullArgs = [text, '--output-format', 'stream-json'];
    } else {
      // Generic: just pass args and prompt
      fullArgs = [...agentArgs, text];
    }

    try {
      _process = await Process.start(
        agentCommand,
        fullArgs,
        workingDirectory: _cwd,
      );

      _turnCompleter = Completer<void>();

      // Collect output
      final outputBuffer = StringBuffer();
      var streamBuffer = '';

      // Process stdout
      _process!.stdout.transform(utf8.decoder).listen((data) {
        outputBuffer.write(data);
        streamBuffer += data;

        while (true) {
          final index = streamBuffer.indexOf('\n');
          if (index == -1) break;

          final line = streamBuffer.substring(0, index);
          streamBuffer = streamBuffer.substring(index + 1);
          _tryEmitUpdate(line);
        }
      });

      // Process stderr - forward important messages to UI
      _process!.stderr.transform(utf8.decoder).listen((data) {
        // ... (stderr processing kept as is) ...
        print('Agent stderr: $data');

        // Emit stderr as status updates to the UI
        for (final line in data.split('\n')) {
          final trimmed = line.trim();
          if (trimmed.isEmpty) continue;

          // Filter out noise messages
          if (trimmed.contains('cached credentials') ||
              trimmed.contains('Loaded cached') ||
              trimmed.contains('Using cached') ||
              trimmed.startsWith('Gemini CLI') ||
              trimmed.startsWith('Version:') ||
              // Codex specific noise
              trimmed.contains('Codex CLI') ||
              trimmed.contains('config:') ||
              trimmed.startsWith('provider:') ||
              trimmed.startsWith('model:') ||
              trimmed.startsWith('workdir:') ||
              trimmed.contains('Initializing...') ||
              trimmed.isEmpty) {
            continue;
          }

          // Determine message type and emoji based on content
          String emoji = 'ℹ️';
          String updateType = 'agent_status';

          if (trimmed.contains('ERROR') || trimmed.contains('error')) {
            emoji = '❌';
          } else if (trimmed.contains('Reconnecting')) {
            emoji = '🔄';
            updateType = 'agent_status_progress'; // Replace previous line
          } else if (trimmed.contains('ready') || trimmed.contains('Ready')) {
            emoji = '✅';
          } else if (trimmed.contains('starting') ||
              trimmed.contains('Starting')) {
            emoji = '⏳';
          } else if (trimmed.startsWith('---') ||
              trimmed.contains('workdir:') ||
              trimmed.contains('model:') ||
              trimmed.contains('provider:')) {
            emoji = '⚙️';
          }

          _messageController.add({
            'method': 'session/update',
            'params': {
              'sessionId': _sessionId,
              'update': {
                'sessionUpdate': updateType,
                'content': {'type': 'text', 'text': '$emoji $trimmed'},
              },
            },
          });
        }
      });

      // Wait for process to complete OR explicit completion signal (for Gemini)
      // This prevents "Thinking Forever" when process stays alive.
      await Future.any([_process!.exitCode, _turnCompleter!.future]);

      // If we finished via the completer (Gemini result), we can consider it a success.
      // If we finished via exitCode, check if it was error.
      // BUT, exitCode future completes with int. completer with void.
      // Future.any returns the result of the first one.
      // We don't strictly need the exit code if we trust the API result.

      // Removed the fullOutput dump to prevent duplicate raw JSON leakage.

      return {'stopReason': 'end_turn'};
    } catch (e) {
      return {'stopReason': 'error', 'error': e.toString()};
    }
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
      final promptStr = params is Map
          ? (params['prompt'] as List).first['text'] as String
          : params.toString();
      return prompt(promptStr);
    }

    throw UnimplementedError('Method $method not implemented in AgentAdapter');
  }

  @override
  Future<void> sendNotification(String method, [dynamic params]) async {
    if (method == 'session/cancel') {
      await cancel();
    }
  }

  // Completer to signal end of turn (for agents that don't exit immediately)
  Completer<void>? _turnCompleter;

  // Track emitted text to avoid duplicates
  final Set<String> _emittedText = {};

  void _tryEmitUpdate(String data) {
    // Try to parse as JSON-RPC or stream-json format
    for (final line in data.split('\n')) {
      if (line.trim().isEmpty) continue;

      try {
        final json = jsonDecode(line);

        // Handle different response formats
        if (json is Map<String, dynamic>) {
          String? text;
          String? toolName;

          // Gemini JSONL format: {"type":"message","role":"assistant","content":"..."}
          final type = json['type'] as String?;

          switch (type) {
            case 'message':
              final role = json['role'] as String?;
              if (role == 'assistant') {
                text = json['content'] as String?;
              }
              // Skip user messages - we already echoed them
              break;
            case 'tool_use':
              // Show tool being called
              toolName = json['tool_name'] as String?;
              final input = json['input'] as Map<String, dynamic>?;

              if (toolName != null) {
                var title = _formatToolName(toolName);

                // Add details if available
                if (input != null) {
                  if (input.containsKey('path')) {
                    title += ' ${input['path']}';
                  } else if (input.containsKey('file')) {
                    title += ' ${input['file']}';
                  } else if (input.containsKey('command')) {
                    final cmd = input['command'].toString();
                    // Truncate long commands
                    title +=
                        ' ${cmd.length > 50 ? '${cmd.substring(0, 50)}...' : cmd}';
                  } else if (input.containsKey('query')) {
                    title += ' "${input['query']}"';
                  }
                }

                _messageController.add({
                  'method': 'session/update',
                  'params': {
                    'sessionId': _sessionId,
                    'update': {
                      'sessionUpdate': 'tool_call',
                      'toolCallId': json['tool_id'] ?? '',
                      'title': title,
                      'status': 'running',
                    },
                  },
                });
              }
              break;
            case 'tool_result':
              // Show tool completed with output
              final status = json['status'] as String?;
              String? output;

              if (json['content'] is List) {
                final contentList = json['content'] as List;
                if (contentList.isNotEmpty) {
                  // Extract text content
                  final textItem = contentList.firstWhere(
                    (item) => item['type'] == 'text',
                    orElse: () => null,
                  );
                  output = textItem?['text']?.toString();
                }
              } else if (json['output'] != null) {
                output = json['output'].toString();
              }

              _messageController.add({
                'method': 'session/update',
                'params': {
                  'sessionId': _sessionId,
                  'update': {
                    'sessionUpdate': 'tool_call_update',
                    'toolCallId': json['tool_id'] ?? '',
                    'title': 'Tool',
                    'status': status == 'success' ? 'completed' : 'failed',
                    'output': output,
                  },
                },
              });
              break;
            case 'init':
              // Skip metadata
              break;
            case 'result':
              // End of turn signal from Gemini
              if (_turnCompleter != null && !_turnCompleter!.isCompleted) {
                _turnCompleter!.complete();
              }
              break;
            default:
              // Claude stream-json format
              if (json.containsKey('result')) {
                text = json['result']?['message']?['content'] as String?;
              }
              // Codex format
              else if (json.containsKey('content') &&
                  !json.containsKey('type')) {
                text = json['content'] as String?;
              }
              // Generic text
              else if (json.containsKey('text')) {
                text = json['text'] as String?;
              }
          }

          // Emit assistant text, avoiding duplicates
          if (text != null && text.isNotEmpty && !_emittedText.contains(text)) {
            _emittedText.add(text);
            _messageController.add({
              'method': 'session/update',
              'params': {
                'sessionId': _sessionId,
                'update': {
                  'sessionUpdate': 'agent_message_chunk',
                  'content': {'type': 'text', 'text': text},
                },
              },
            });
          }
        }
      } catch (_) {
        // Not JSON - skip anything that looks like JSON but failed
      }
    }
  }

  String _formatToolName(String toolName) {
    // Convert tool_name to friendly format
    return toolName
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isNotEmpty
              ? '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}'
              : '',
        )
        .join(' ');
  }

  Future<void> cancel() async {
    _process?.kill();
  }

  Future<void> close() async {
    _process?.kill();
    await _messageController.close();
  }
}

/// Factory to create the right adapter/transport for an agent
class AgentFactory {
  /// Create an adapter or transport based on agent config
  static AgentTransport createTransport(AgentConfig config) {
    // For now, use AcpTransport which handles newline-delimited JSON
    // The agent CLIs with ACP flags should speak this format
    return AcpTransport(config.command, config.args);
  }

  /// Create a Dart-based adapter for agents without ACP support
  static AgentAdapter createAdapter(AgentConfig config) {
    return AgentAdapter(
      agentCommand: config.command,
      agentArgs: config.args,
      protocol: config.protocol,
    );
  }
}
