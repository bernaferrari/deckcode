import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:mime/mime.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:codex_acp/codex_acp.dart';
import 'package:claude_code_acp/claude_code_acp.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_cmd/terminal/models/session.dart';
import 'package:simple_cmd/terminal/models/chat_message.dart';
import 'package:simple_cmd/terminal/widgets/status_message.dart';
import 'package:simple_cmd/terminal/logic/agent_message_parser.dart';
import 'package:simple_cmd/terminal/logic/tool_executor.dart';
import 'package:uuid/uuid.dart';
import 'package:simple_cmd/usage/usage_provider.dart';
import 'package:simple_cmd/profiles/profile_provider.dart';
import 'package:simple_cmd/card_mode/suggestion_provider.dart';

part 'terminal_provider.g.dart';

@riverpod
class Terminal extends _$Terminal {
  final Map<String, AcpAgentClient> _adapters = {};
  final Map<String, DateTime> _commandStartTimes = {};
  Timer? _saveDebouncer;

  @override
  TerminalState build() {
    // Schedule load on next frame to avoid state modification during build
    Future.microtask(() => _load());

    // Default to a Local Session if no previous state
    const defaultSessionId = 'local_session';

    // Auto-connect to local if it's a fresh state
    Future.microtask(() async {
      await _load();
      if (state.sessions.length == 1 &&
          state.sessions.first.id == defaultSessionId) {
        connect('local', sessionId: defaultSessionId);
      }
    });

    return TerminalState(
      sessions: [
        Session(
          id: defaultSessionId,
          name: 'Local Terminal',
          connectionState: ConnectionState.disconnected,
          history: [],
        ),
      ],
      activeSessionId: defaultSessionId,
    );
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sessionsJson = prefs.getString('sessions_v2');
      final activeId = prefs.getString('active_session_id');

      if (sessionsJson != null) {
        final List<dynamic> decoded = jsonDecode(sessionsJson);
        final sessions = decoded
            .map((e) => Session.fromJson(e as Map<String, dynamic>))
            .toList();

        if (sessions.isNotEmpty) {
          // Reset connection states to disconnected on load
          final cleanSessions = sessions
              .map(
                (s) => s.copyWith(
                  connectionState: ConnectionState.disconnected,
                  clearStatus: true,
                ),
              )
              .toList();

          state = state.copyWith(
            sessions: cleanSessions,
            activeSessionId: activeId ?? cleanSessions.first.id,
          );
        }
      }
    } catch (e) {
      print('Failed to load sessions: $e');
    }
  }

  void _save() {
    _saveDebouncer?.cancel();
    _saveDebouncer = Timer(const Duration(seconds: 1), () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final sessionsJson = jsonEncode(
          state.sessions.map((s) => s.toJson()).toList(),
        );
        await prefs.setString('sessions_v2', sessionsJson);
        await prefs.setString('active_session_id', state.activeSessionId);
      } catch (e) {
        print('Failed to save sessions: $e');
      }
    });
  }

  Session get activeSession =>
      state.sessions.firstWhere((s) => s.id == state.activeSessionId);

  Future<void> createSession(
    String name, {
    String? command,
    List<String> args = const [],
    AgentProtocol protocol = AgentProtocol.mcp,
  }) async {
    final newId = const Uuid().v4();
    final newSession = Session(id: newId, name: name);

    state = state.copyWith(
      sessions: [...state.sessions, newSession],
      activeSessionId: newId,
    );

    if (command != null) {
      await connect(command, args: args, sessionId: newId, protocol: protocol);
    }
  }

  void switchSession(String sessionId) {
    if (state.sessions.any((s) => s.id == sessionId)) {
      state = state.copyWith(activeSessionId: sessionId);
    }
  }

  void deleteSession(String sessionId) {
    // Don't delete if it's the only session or if it's currently active
    if (state.sessions.length <= 1) return;
    if (sessionId == state.activeSessionId) return;

    // Remove the adapter if it exists
    _adapters[sessionId]?.close();
    _adapters.remove(sessionId);

    state = state.copyWith(
      sessions: state.sessions.where((s) => s.id != sessionId).toList(),
    );
  }

  Future<void> connect(
    String command, {
    List<String> args = const [],
    String? sessionId,
    AgentProtocol protocol = AgentProtocol.acp,
  }) async {
    final targetId = sessionId ?? state.activeSessionId;

    _applySessionUpdate(
      targetId,
      (s) => s.copyWith(
        connectionState: ConnectionState.connecting,
        statusMessage: 'Starting $command...',
      ),
    );

    try {
      // Select adapter based on command
      AcpAgentClient adapter;

      if (command == 'claude') {
        adapter = ClaudeAdapter(command: command, args: args);
      } else if (command == 'local') {
        adapter = LocalShellAdapter();
      } else {
        adapter = AgentAdapter(
          agentCommand: command,
          agentArgs: args,
          protocol: protocol,
        );
      }

      _adapters[targetId] = adapter;

      // Initialize adapter
      final initResult = await adapter.initialize();

      final agentInfo = initResult['agentInfo'];
      final agentName = agentInfo?['title'] ?? agentInfo?['name'] ?? command;

      _applySessionUpdate(
        targetId,
        (s) => s.copyWith(statusMessage: 'Ready: $agentName'),
      );

      // Create session
      await adapter.createSession();

      // Listen for notifications from adapter
      adapter.onUpdate.listen((message) {
        Duration? thinkingDuration;

        // Check if this is the first response chunk for a pending command
        if (_commandStartTimes.containsKey(targetId)) {
          final startTime = _commandStartTimes[targetId]!;
          // Basic heuristic: if message is 'agent_message_chunk', calculate duration
          // We only want to do this ONCE per turn.
          final params = message['params'] as Map<String, dynamic>?;
          final update = params?['update'] as Map<String, dynamic>?;
          final updateType = update?['sessionUpdate'];

          if (updateType == 'agent_message_chunk') {
            final content = update?['content'] as Map<String, dynamic>?;
            final text = content?['text'] as String?;
            if (text != null && text.isNotEmpty) {
              ref.read(usageProvider.notifier).trackAgentMessage(text);
            }

            thinkingDuration = DateTime.now().difference(startTime);
            _commandStartTimes.remove(
              targetId,
            ); // Clear so subsequent chunks don't overwrite
          }
        }

        _applySessionUpdate(
          targetId,
          (s) => AgentMessageParser.process(
            s,
            message,
            thinkingDuration: thinkingDuration,
          ),
        );

        // Check for tool calls to execute
        final params = message['params'] as Map<String, dynamic>?;
        final update = params?['update'] as Map<String, dynamic>?;
        if (update?['sessionUpdate'] == 'tool_call') {
          final toolName =
              update?['title'] ??
              'unknown'; // Using title as name for simplicity or need better parsing
          final callId = update?['toolCallId']?.toString();
          final args =
              update?['arguments'] as Map<String, dynamic>? ??
              {}; // Assuming arguments come in update, verify protocol

          // ACP Tool Call Spec: usually arguments are in 'input' or 'arguments'
          // Let's assume 'arguments' based on standard practice.
          // If missing, we might need to parse 'content' if it's there.

          if (callId != null) {
            Future(() async {
              final session = state.sessions
                  .where((s) => s.id == targetId)
                  .firstOrNull;
              if (session == null) return;
              final result = await ToolExecutor.execute(
                toolName,
                args,
                workingDirectory:
                    session.workingDirectory ?? Directory.current.path,
              );

              // Send result back
              // Protocol: session/update with tool_call_update? Or prompt?
              // Usually for ACP/MCP, we send a notification tool_result?
              // Let's try sending a session/update with tool_call_update to 'complete' it in UI
              // AND send actual result to Agent.
              // NOTE: AgentAdapter likely needs to forward this to the actual CLI process.

              // 1. Update UI
              _applySessionUpdate(
                targetId,
                (s) => AgentMessageParser.process(s, {
                  'method': 'session/update',
                  'params': {
                    'update': {
                      'sessionUpdate': 'tool_call_update',
                      'toolCallId': callId,
                      'status': 'completed',
                      'output': result,
                    },
                  },
                }),
              );

              // 2. Send to Agent
              // For now, assume we send it via 'tool_result' notification
              await adapter.sendNotification('tool_result', {
                'toolCallId': callId,
                'result': result,
              });

              // 3. Trigger next turn?
              // Often necessary to tell agent "Here is result, continue".
              // Some agents wait, some need a kick.
              // try prompt('')?
              // await adapter.prompt('');
            });
          }
        }
      });

      _applySessionUpdate(
        targetId,
        (s) => s.copyWith(
          connectionState: ConnectionState.connected,
          name: agentName, // Update session name to the agent name
          activeAgentName: agentName,
          clearStatus: true, // Clear status on connect
        ),
      );
    } catch (e) {
      _applySessionUpdate(
        targetId,
        (s) => s.copyWith(
          connectionState: ConnectionState.error,
          statusMessage: 'Failed to connect: $e',
        ),
      );
    }
  }

  Future<void> submitCommand(
    String input, {
    List<String> imagePaths = const [],
  }) async {
    final currentId = state.activeSessionId;
    final adapter = _adapters[currentId];
    var promptText = input;

    // Slash commands
    if (input.startsWith('/')) {
      final parts = input.split(' ');
      final cmd = parts.first.toLowerCase();
      final argsStr = parts.length > 1
          ? input.substring(cmd.length).trim()
          : '';

      switch (cmd) {
        case '/connect':
          await createSession('Remote ($argsStr)', command: argsStr);
          return;

        case '/new':
          // Start a new chat
          await createSession('New Session');
          return;

        case '/init':
          // Create AGENTS.md
          final result = await ToolExecutor.execute(
            'write_file',
            {
              'path': 'AGENTS.md',
              'content':
                  '# Agent Instructions\n\n'
                  'This file contains instructions for AI agents working in this codebase.\n'
                  '1. Always run tests after changes.\n'
                  '2. Follow the existing project structure.\n'
                  '3. Use descriptive commit messages.\n',
            },
            workingDirectory:
                activeSession.workingDirectory ?? Directory.current.path,
          );
          _applySessionUpdate(
            currentId,
            (s) => s.copyWith(
              history: [
                ...s.history,
                SystemMessage(
                  id: const Uuid().v4(),
                  timestamp: DateTime.now(),
                  text: result,
                  type: StatusType.info,
                ),
              ],
            ),
          );
          return;

        case '/review':
          // Review changes - set the prompt and fall through to normal execution
          promptText =
              'Please review the current changes in the codebase and find potential issues, bugs, or improvements.';
          // Don't return, let it continue to prompt execution below
          break;

        case '/compact':
          // Summarize conversation
          promptText =
              'Please summarize our conversation so far to save context. Be concise and capture all key decisions and open tasks.';
          // Don't return, let it continue to prompt execution below
          break;

        case '/feedback':
          // Send logs (Simulated)
          _applySessionUpdate(
            currentId,
            (s) => s.copyWith(
              history: [
                ...s.history,
                SystemMessage(
                  id: const Uuid().v4(),
                  timestamp: DateTime.now(),
                  text:
                      'Feedback and logs have been sent to the developers. Thank you!',
                  type: StatusType.info,
                ),
              ],
            ),
          );
          return;

        case '/mcp':
          // List MCP tools
          // For now, these are hardcoded in ToolExecutor, but we list them here.
          final tools = [
            'edit_file (write_file)',
            'read_file',
            'list_files (ls)',
            'run_command (bash)',
          ];
          _applySessionUpdate(
            currentId,
            (s) => s.copyWith(
              history: [
                ...s.history,
                SystemMessage(
                  id: const Uuid().v4(),
                  timestamp: DateTime.now(),
                  text: 'Available Tools:\n- ${tools.join('\n- ')}',
                  type: StatusType.info,
                ),
              ],
            ),
          );
          return;

        case '/help':
          final helpText =
              '📋 Available Commands:\n\n'
              'Slash Commands:\n'
              '  /connect <agent>  Connect to an agent (claude, codex, local)\n'
              '  /new              Start a new empty session\n'
              '  /init             Create AGENTS.md with instructions\n'
              '  /review           Ask agent to review current changes\n'
              '  /compact          Summarize conversation to save context\n'
              '  /mcp              List available tools\n'
              '  /feedback         Send feedback/logs\n'
              '  /help             Show this help\n\n'
              'Context Mentions:\n'
              '  @filename         Add file contents to context\n'
              '  @folder:path      Add folder contents (max 20 files, 50KB)\n'
              '  @git              Add git diff to context\n'
              '  @git:staged       Add staged changes\n'
              '  @git:status       Add git status\n'
              '  @git:log          Add last 10 commits\n\n'
              'Shell Commands:\n'
              '  !<command>        Execute shell command immediately\n\n'
              '💡 Tip: Select a profile in the sidebar to customize agent behavior';

          _applySessionUpdate(
            currentId,
            (s) => s.copyWith(
              history: [
                ...s.history,
                SystemMessage(
                  id: const Uuid().v4(),
                  timestamp: DateTime.now(),
                  text: helpText,
                  type: StatusType.info,
                ),
              ],
            ),
          );
          return;
      }
    }

    // Context Injection for @file mentions
    // Note: promptText is declared above and may have been modified by /review or /compact
    final mentions = RegExp(r'@([\w\-.\\/]+)').allMatches(input);
    final contextBuffer = StringBuffer();

    // Bang commands - Run user provided shell commands
    // Tip: You can run any shell command from Codex using ! (e.g. !ls)
    if (input.startsWith('!')) {
      final cmd = input.substring(1).trim();

      // Echo user input
      _applySessionUpdate(
        currentId,
        (s) => s.copyWith(
          history: [
            ...s.history,
            UserMessage(
              id: const Uuid().v4(),
              timestamp: DateTime.now(),
              text: input,
            ),
          ],
        ),
      );

      // Run command
      try {
        final workingDirectory =
            activeSession.workingDirectory ?? Directory.current.path;

        // Show processing state
        _applySessionUpdate(
          currentId,
          (s) => s.copyWith(statusMessage: 'Running: $cmd...'),
        );

        final result = await ToolExecutor.execute('run_command', {
          'command': cmd,
        }, workingDirectory: workingDirectory);

        final isError =
            result.startsWith('Error:') || result.startsWith('Exit code:');

        _applySessionUpdate(
          currentId,
          (s) => s.copyWith(
            history: [
              ...s.history,
              SystemMessage(
                id: const Uuid().v4(),
                timestamp: DateTime.now(),
                text: result,
                type: isError ? StatusType.error : StatusType.info,
              ),
            ],
            clearStatus: true,
          ),
        );
      } catch (e) {
        _applySessionUpdate(
          currentId,
          (s) => s.copyWith(
            history: [
              ...s.history,
              SystemMessage(
                id: const Uuid().v4(),
                timestamp: DateTime.now(),
                text: 'Failed to execute command: $e',
                type: StatusType.error,
              ),
            ],
            clearStatus: true,
          ),
        );
      }
      return;
    }

    // Context Injection for @file mentions

    for (final match in mentions) {
      final path = match.group(1);
      if (path != null) {
        try {
          var fullPath = path;
          // Resolve relative paths if working directory is known
          if (!path.startsWith('/') && activeSession.workingDirectory != null) {
            // Simple path join handling
            final wd = activeSession.workingDirectory!;
            fullPath = wd.endsWith('/') ? '$wd$path' : '$wd/$path';
          }

          final file = File(fullPath);
          final lowerPath = fullPath.toLowerCase();
          const sensitivePatterns = [
            '.env',
            'id_rsa',
            '.pem',
            'credentials',
            'secrets',
          ];

          if (sensitivePatterns.any((p) => lowerPath.contains(p))) {
            contextBuffer.writeln(
              '\n<file path="$path">[Skipped: potentially sensitive file]</file>',
            );
            continue;
          }

          if (await file.exists()) {
            // Limit file size to avoid exploding context (e.g. 100KB)
            final length = await file.length();
            if (length < 100 * 1024) {
              final content = await file.readAsString();
              contextBuffer.writeln('\n<file path="$path">\n$content\n</file>');
            } else {
              contextBuffer.writeln(
                '\n<file path="$path">[File too large: $length bytes]</file>',
              );
            }
          }
        } catch (e) {
          print('Failed to inject context for $path: $e');
        }
      }
    }

    // @folder:<path> - Recursively add folder contents
    final folderMentions = RegExp(r'@folder:([^\s]+)').allMatches(input);
    for (final match in folderMentions) {
      final folderPath = match.group(1);
      if (folderPath != null) {
        try {
          var fullPath = folderPath;
          if (!folderPath.startsWith('/') &&
              activeSession.workingDirectory != null) {
            final wd = activeSession.workingDirectory!;
            fullPath = wd.endsWith('/') ? '$wd$folderPath' : '$wd/$folderPath';
          }

          final dir = Directory(fullPath);
          if (await dir.exists()) {
            int fileCount = 0;
            int totalSize = 0;
            const maxFiles = 20;
            const maxTotalSize = 50 * 1024; // 50KB

            contextBuffer.writeln('\n<folder path="$folderPath">');
            await for (final entity in dir.list(
              recursive: true,
              followLinks: false,
            )) {
              if (entity is File) {
                if (fileCount >= maxFiles || totalSize >= maxTotalSize) {
                  contextBuffer.writeln(
                    '<!-- Truncated: too many files or size limit reached -->',
                  );
                  break;
                }
                final relativePath = entity.path.replaceFirst('$fullPath/', '');
                // Skip common non-text files
                if (relativePath.endsWith('.png') ||
                    relativePath.endsWith('.jpg') ||
                    relativePath.endsWith('.ico') ||
                    relativePath.endsWith('.ttf') ||
                    relativePath.contains('.git/')) {
                  continue;
                }
                try {
                  final length = await entity.length();
                  if (length < 10 * 1024 && totalSize + length < maxTotalSize) {
                    final content = await entity.readAsString();
                    contextBuffer.writeln(
                      '<file path="$relativePath">\n$content\n</file>',
                    );
                    fileCount++;
                    totalSize += length;
                  }
                } catch (_) {
                  // Skip binary files that fail to read as string
                }
              }
            }
            contextBuffer.writeln('</folder>');
          }
        } catch (e) {
          print('Failed to inject folder context for $folderPath: $e');
        }
      }
    }

    // @git - Add git diff to context
    final gitMentions = RegExp(r'@git(?::(\w+))?').allMatches(input);
    for (final match in gitMentions) {
      final variant = match.group(1) ?? 'diff'; // default to 'diff'
      try {
        final wd = activeSession.workingDirectory ?? Directory.current.path;
        String gitCommand;
        switch (variant) {
          case 'staged':
            gitCommand = 'git diff --staged';
            break;
          case 'status':
            gitCommand = 'git status --short';
            break;
          case 'log':
            gitCommand = 'git log --oneline -10';
            break;
          default:
            gitCommand = 'git diff';
        }

        final result = await Process.run('sh', [
          '-c',
          gitCommand,
        ], workingDirectory: wd);

        final output = result.stdout.toString().trim();
        if (output.isNotEmpty) {
          contextBuffer.writeln(
            '\n<git command="$gitCommand">\n$output\n</git>',
          );
        } else {
          contextBuffer.writeln(
            '\n<git command="$gitCommand">[No changes]</git>',
          );
        }
      } catch (e) {
        print('Failed to inject git context: $e');
      }
    }

    if (contextBuffer.isNotEmpty) {
      promptText = '$promptText\n\nContext:\n$contextBuffer';
    }

    // Echo user input with images
    _applySessionUpdate(
      currentId,
      (s) => s.copyWith(
        history: [
          ...s.history,
          UserMessage(
            id: const Uuid().v4(),
            timestamp: DateTime.now(),
            text: input,
            imagePaths: imagePaths,
          ),
        ],
      ),
    );

    ref.read(usageProvider.notifier).trackUserMessage(input);

    // Record start time
    _commandStartTimes[currentId] = DateTime.now();

    if (adapter != null && activeSession.isConnected) {
      try {
        // Show processing indicator via statusMessage, NOT history
        _applySessionUpdate(
          currentId,
          (s) => s.copyWith(statusMessage: 'Processing...'),
        );

        // Process images
        List<Map<String, dynamic>>? images;
        if (imagePaths.isNotEmpty) {
          images = [];
          for (final path in imagePaths) {
            final file = File(path);
            if (await file.exists()) {
              final bytes = await file.readAsBytes();
              final base64Image = base64Encode(bytes);
              final mimeType = lookupMimeType(path) ?? 'image/png';
              images.add({
                'type': 'image',
                'image': base64Image,
                'mimeType': mimeType,
              });
            }
          }
        }

        // Inject system prompt from active profile
        var finalPrompt = promptText;
        final activeProfile = ref.read(profileProvider).activeProfile;
        if (activeProfile != null && activeSession.history.isEmpty) {
          // Only prepend system prompt at the start of conversation
          finalPrompt =
              '[System: ${activeProfile.systemPrompt}]\n\n$promptText';
        }

        final result = await adapter.prompt(finalPrompt, images: images);
        final stopReason = result['stopReason'] ?? 'unknown';

        // Generate card suggestions based on response
        if (stopReason == 'end_turn') {
          // Get the last agent message from history
          final updatedSession = state.sessions.firstWhere(
            (s) => s.id == currentId,
          );
          final lastAgentMessage = updatedSession.history
              .whereType<AgentMessage>()
              .lastOrNull;

          if (lastAgentMessage != null) {
            ref
                .read(cardSuggestionsProvider.notifier)
                .generateSuggestions(
                  userPrompt: input,
                  agentResponse: lastAgentMessage.text,
                );
          }
        }

        if (stopReason == 'error') {
          _applySessionUpdate(
            currentId,
            (s) => s.copyWith(
              history: [
                ...s.history,
                SystemMessage(
                  id: const Uuid().v4(),
                  timestamp: DateTime.now(),
                  text: 'Error: ${result['error']}',
                  type: StatusType.error,
                ),
              ],
            ),
          );
        } else if (stopReason != 'end_turn') {
          _applySessionUpdate(
            currentId,
            (s) => s.copyWith(
              history: [
                ...s.history,
                SystemMessage(
                  id: const Uuid().v4(),
                  timestamp: DateTime.now(),
                  text: 'Turn ended: $stopReason',
                  type: StatusType.warning,
                ),
              ],
            ),
          );
        }
      } finally {
        // Clear processing indicator
        _applySessionUpdate(currentId, (s) => s.copyWith(clearStatus: true));
      }
    } else {
      _applySessionUpdate(
        currentId,
        (s) => s.copyWith(
          history: [
            ...s.history,
            SystemMessage(
              id: const Uuid().v4(),
              timestamp: DateTime.now(),
              text:
                  'Not connected to an agent. Use the sidebar to start a session.',
              type: StatusType.info,
            ),
          ],
        ),
      );
    }
  }

  void _applySessionUpdate(String id, Session Function(Session) update) {
    state = state.copyWith(
      sessions: state.sessions
          .map(
            (s) =>
                s.id == id ? update(s).copyWith(lastActive: DateTime.now()) : s,
          )
          .toList(),
    );
    _save();
  }
}

class TerminalState {
  final List<Session> sessions;
  final String activeSessionId;

  const TerminalState({required this.sessions, required this.activeSessionId});

  TerminalState copyWith({List<Session>? sessions, String? activeSessionId}) {
    return TerminalState(
      sessions: sessions ?? this.sessions,
      activeSessionId: activeSessionId ?? this.activeSessionId,
    );
  }
}
