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
import 'package:uuid/uuid.dart';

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

    const defaultSessionId = 'new_chat';

    return TerminalState(
      sessions: [
        Session(
          id: defaultSessionId,
          name: 'New Chat',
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
        final sessions =
            decoded
                .map((e) => Session.fromJson(e as Map<String, dynamic>))
                .toList();

        if (sessions.isNotEmpty) {
          // Reset connection states to disconnected on load
          final cleanSessions =
              sessions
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

    // Slash commands
    if (input.startsWith('/connect ')) {
      final cmd = input.substring(9);
      await createSession('Remote ($cmd)', command: cmd);
      return;
    }

    // Context Injection for @file mentions
    var promptText = input;
    final mentions = RegExp(r'@([\w\-.\\/]+)').allMatches(input);
    final contextBuffer = StringBuffer();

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
          if (await file.exists()) {
            // Limit file size to avoid exploding context (e.g. 100KB)
            final length = await file.length();
            if (length < 100 * 1024) {
              final content = await file.readAsString();
              contextBuffer.writeln('\n<file path="$path">\n$content\n</file>');
            } else {
              contextBuffer.writeln(
                '\n<file path="$path">[File too large: ${length} bytes]</file>',
              );
            }
          }
        } catch (e) {
          print('Failed to inject context for $path: $e');
        }
      }
    }

    if (contextBuffer.isNotEmpty) {
      promptText = '$promptText\n\nContext:\n$contextBuffer';
    }

    // Echo user input
    // TODO: Store images in UserMessage for history rendering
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

        final result = await adapter.prompt(promptText, images: images);
        final stopReason = result['stopReason'] ?? 'unknown';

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
      sessions:
          state.sessions
              .map(
                (s) =>
                    s.id == id
                        ? update(s).copyWith(lastActive: DateTime.now())
                        : s,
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
