import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:codex_acp/codex_acp.dart';
import 'package:claude_code_acp/claude_code_acp.dart';
import 'package:simple_cmd/terminal/models/session.dart';
import 'package:uuid/uuid.dart';

part 'terminal_provider.g.dart';

@riverpod
class Terminal extends _$Terminal {
  final Map<String, AcpAgentClient> _adapters = {};

  @override
  TerminalState build() {
    const defaultSessionId = 'new_chat'; // Unique ID for startup session

    return TerminalState(
      sessions: [
        const Session(
          id: defaultSessionId,
          name: 'New Chat',
          connectionState: ConnectionState.disconnected,
          history: [],
        ),
      ],
      activeSessionId: defaultSessionId,
    );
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

    state = _updateSession(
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

      state = _updateSession(
        targetId,
        (s) => s.copyWith(statusMessage: 'Ready: $agentName'),
      );

      // Create session
      await adapter.createSession();

      // Listen for notifications from adapter
      adapter.onUpdate.listen((message) {
        _handleAdapterMessage(targetId, message);
      });

      state = _updateSession(
        targetId,
        (s) => s.copyWith(
          connectionState: ConnectionState.connected,
          name: agentName, // Update session name to the agent name
          activeAgentName: agentName,
          statusMessage: null, // Clear status on connect
        ),
      );
    } catch (e) {
      state = _updateSession(
        targetId,
        (s) => s.copyWith(
          connectionState: ConnectionState.error,
          statusMessage: 'Failed to connect: $e',
        ),
      );
    }
  }

  void _handleAdapterMessage(String sessionId, Map<String, dynamic> message) {
    final method = message['method'];

    if (method == 'session/update') {
      final params = message['params'] as Map<String, dynamic>?;
      final update = params?['update'] as Map<String, dynamic>?;
      final updateType = update?['sessionUpdate'];

      switch (updateType) {
        case 'agent_message_chunk':
          final content = update?['content'] as Map<String, dynamic>?;
          if (content?['type'] == 'text') {
            final text = content?['text'] as String?;
            if (text != null && text.isNotEmpty) {
              state = _updateSession(
                sessionId,
                (s) => s.copyWith(history: [...s.history, text]),
              );
            }
          }
          break;
        case 'agent_status':
          // Status messages from agent stderr (reconnecting, errors, config, etc.)
          final content = update?['content'] as Map<String, dynamic>?;
          if (content?['type'] == 'text') {
            final text = content?['text'] as String?;
            if (text != null && text.isNotEmpty) {
              state = _updateSession(
                sessionId,
                (s) => s.copyWith(history: [...s.history, text]),
              );
            }
          }
          break;
        case 'agent_status_progress':
          // Progress updates that replace the previous line (e.g., Reconnecting 1/5 → 2/5)
          final content = update?['content'] as Map<String, dynamic>?;
          if (content?['type'] == 'text') {
            final text = content?['text'] as String?;
            if (text != null && text.isNotEmpty) {
              state = _updateSession(sessionId, (s) {
                final history = [...s.history];
                // Replace last line if it was also a progress (🔄) message
                if (history.isNotEmpty && history.last.startsWith('🔄')) {
                  history[history.length - 1] = text;
                } else {
                  history.add(text);
                }
                return s.copyWith(history: history);
              });
            }
          }
          break;
        case 'agent_thought_chunk':
          // Thinking/reasoning from agent
          final content = update?['content'] as Map<String, dynamic>?;
          if (content?['type'] == 'text') {
            final text = content?['text'] as String?;
            if (text != null && text.isNotEmpty) {
              state = _updateSession(
                sessionId,
                (s) => s.copyWith(history: [...s.history, '💭 $text']),
              );
            }
          }
          break;
        case 'plan':
          final entries = update?['entries'] as List?;
          if (entries != null && entries.isNotEmpty) {
            final planText = entries.map((e) => '• ${e['content']}').join('\n');
            state = _updateSession(
              sessionId,
              (s) => s.copyWith(history: [...s.history, '📋 Plan:\n$planText']),
            );
          }
          break;
        case 'tool_call':
          final title = update?['title'] ?? 'Tool';
          final status = update?['status'] ?? 'pending';
          state = _updateSession(
            sessionId,
            (s) => s.copyWith(history: [...s.history, '🔧 $title ($status)']),
          );
          break;
        case 'tool_call_update':
          final title = update?['title'] ?? 'Tool';
          final status = update?['status'] ?? 'completed';
          state = _updateSession(
            sessionId,
            (s) => s.copyWith(history: [...s.history, '🔧 $title: $status']),
          );
          break;
      }
    }
  }

  Future<void> submitCommand(String input) async {
    final currentId = state.activeSessionId;
    final adapter = _adapters[currentId];

    // Slash commands
    if (input.startsWith('/connect ')) {
      final cmd = input.substring(9);
      await createSession('Remote ($cmd)', command: cmd);
      return;
    }

    // Echo user input
    state = _updateSession(
      currentId,
      (s) => s.copyWith(history: [...s.history, '> $input']),
    );

    if (adapter != null && activeSession.isConnected) {
      try {
        // Send to agent using the Dart adapter
        state = _updateSession(
          currentId,
          (s) => s.copyWith(history: [...s.history, '⏳ Processing...']),
        );

        final result = await adapter.prompt(input);
        final stopReason = result['stopReason'] ?? 'unknown';

        if (stopReason == 'error') {
          state = _updateSession(
            currentId,
            (s) => s.copyWith(
              history: [...s.history, '❌ Error: ${result['error']}'],
            ),
          );
        } else if (stopReason != 'end_turn') {
          state = _updateSession(
            currentId,
            (s) => s.copyWith(
              history: [...s.history, '⚠️ Turn ended: $stopReason'],
            ),
          );
        }
      } catch (e) {
        state = _updateSession(
          currentId,
          (s) => s.copyWith(history: [...s.history, '❌ Error: $e']),
        );
      }
    } else {
      // Local Shell - command just stays echoed
      state = _updateSession(
        currentId,
        (s) => s.copyWith(
          history: [
            ...s.history,
            '💡 Not connected to an agent. Use the sidebar to start a session.',
          ],
        ),
      );
    }
  }

  TerminalState _updateSession(String id, Session Function(Session) update) {
    return state.copyWith(
      sessions: state.sessions.map((s) => s.id == id ? update(s) : s).toList(),
    );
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
