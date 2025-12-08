import 'dart:async';
import 'dart:convert';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:codex_acp/codex_acp.dart';
import 'package:claude_code_acp/claude_code_acp.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_cmd/terminal/models/session.dart';
import 'package:simple_cmd/terminal/models/chat_message.dart';
import 'package:simple_cmd/terminal/widgets/status_message.dart';
import 'package:uuid/uuid.dart';

part 'terminal_provider.g.dart';

@riverpod
class Terminal extends _$Terminal {
  final Map<String, AcpAgentClient> _adapters = {};
  Timer? _saveDebouncer;

  @override
  TerminalState build() {
    // Schedule load on next frame to avoid state modification during build
    Future.microtask(() => _load());

    const defaultSessionId = 'new_chat';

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
                  statusMessage: null,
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
        _handleAdapterMessage(targetId, message);
      });

      _applySessionUpdate(
        targetId,
        (s) => s.copyWith(
          connectionState: ConnectionState.connected,
          name: agentName, // Update session name to the agent name
          activeAgentName: agentName,
          statusMessage: null, // Clear status on connect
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
              _applySessionUpdate(sessionId, (s) {
                // Append to last AgentMessage if it exists and we want to stream?
                // For now, let's just add new chunks as separate messages or handle streaming later.
                // Actually, simpler to add new message.
                // But multiple chunks might be noisy. Let's see if we can merge.
                final last = s.history.isNotEmpty ? s.history.last : null;
                if (last is AgentMessage) {
                  // Update last message
                  final updated = AgentMessage(
                    id: last.id,
                    timestamp: last.timestamp,
                    text: last.text + text,
                    agentName: last.agentName,
                  );
                  return s.copyWith(
                    history: [
                      ...s.history.sublist(0, s.history.length - 1),
                      updated,
                    ],
                  );
                } else {
                  return s.copyWith(
                    history: [
                      ...s.history,
                      AgentMessage(
                        id: const Uuid().v4(),
                        timestamp: DateTime.now(),
                        text: text,
                        agentName: s.activeAgentName ?? 'Agent',
                      ),
                    ],
                  );
                }
              });
            }
          }
          break;
        case 'agent_status':
        case 'agent_status_progress':
          final content = update?['content'] as Map<String, dynamic>?;
          if (content?['type'] == 'text') {
            var text = content?['text'] as String?;
            if (text != null && text.isNotEmpty) {
              // Aggressive noise filtering
              final ignoredPrefixes = [
                '--------',
                'workdir:',
                'model:',
                'provider:',
                'approval:',
                'sandbox:',
                'reasoning effort:',
                'reasoning summaries:',
                'session id:',
                'user',
                'assistant',
              ];

              if (ignoredPrefixes.any(
                (p) => text.trim().toLowerCase().startsWith(p),
              ))
                return;

              // Use SystemMessage for status
              final isProgress = updateType == 'agent_status_progress';
              final isError = text.toLowerCase().contains('error');
              final type = isError ? StatusType.error : StatusType.info;

              _applySessionUpdate(sessionId, (s) {
                // Try to merge with previous SystemMessage to reduce spam
                if (s.history.isNotEmpty && s.history.last is SystemMessage) {
                  final last = s.history.last as SystemMessage;

                  // SMART MERGE: Reconnecting
                  // If both are "Reconnecting...", always replace, regardless of time gap.
                  // This handles the 1/5, 2/5 sequence perfectly.
                  final isReconnect = text.contains('Reconnecting');
                  if (isReconnect && last.text.contains('Reconnecting')) {
                    return s.copyWith(
                      history: [
                        ...s.history.sublist(0, s.history.length - 1),
                        SystemMessage(
                          id: last.id,
                          timestamp:
                              DateTime.now(), // Update timestamp to show it's fresh
                          text: text,
                          type: type,
                        ),
                      ],
                      statusMessage: isError ? null : s.statusMessage,
                    );
                  }

                  // If progress or mcp startup, replace entirely if it looks like an update
                  if (isProgress &&
                      (last.text.contains('Running') ||
                          last.text.contains('mcp:'))) {
                    return s.copyWith(
                      history: [
                        ...s.history.sublist(0, s.history.length - 1),
                        SystemMessage(
                          id: last.id,
                          timestamp: DateTime.now(),
                          text: text,
                          type: type,
                        ),
                      ],
                      statusMessage: isError ? null : s.statusMessage,
                    );
                  }

                  // If matching type (info/info or error/error), append pattern
                  // But don't merge if the gap is too large (e.g. 5 seconds)
                  final gap = DateTime.now().difference(last.timestamp);
                  if (last.type == type && gap.inSeconds < 5) {
                    return s.copyWith(
                      history: [
                        ...s.history.sublist(0, s.history.length - 1),
                        SystemMessage(
                          id: last.id,
                          timestamp: last.timestamp, // Keep original timestamp
                          text: '${last.text}\n$text',
                          type: type,
                        ),
                      ],
                      statusMessage: isError
                          ? null
                          : s.statusMessage, // Clear thinking on error
                    );
                  }
                }

                return s.copyWith(
                  history: [
                    ...s.history,
                    SystemMessage(
                      id: const Uuid().v4(),
                      timestamp: DateTime.now(),
                      text: text,
                      type: type,
                    ),
                  ],
                  statusMessage: isError
                      ? null
                      : s.statusMessage, // Clear thinking on error
                );
              });
            }
          }
          break;
        case 'agent_thought_chunk':
          // Ignore thoughts for now or handle as system message
          break;
        case 'plan':
          final entries = update?['entries'] as List?;
          if (entries != null && entries.isNotEmpty) {
            final items = entries.map((e) => e['content'] as String).toList();
            _applySessionUpdate(
              sessionId,
              (s) => s.copyWith(
                history: [
                  ...s.history,
                  PlanMessage(
                    id: const Uuid().v4(),
                    timestamp: DateTime.now(),
                    items: items,
                  ),
                ],
              ),
            );
          }
          break;
        case 'tool_call':
          final title = update?['title'] ?? 'Tool';
          final status = update?['status'] ?? 'pending';
          final callId = update?['toolCallId'] ?? const Uuid().v4();

          _applySessionUpdate(
            sessionId,
            (s) => s.copyWith(
              history: [
                ...s.history,
                ToolCallMessage(
                  id: const Uuid().v4(),
                  timestamp: DateTime.now(),
                  toolName: title,
                  callId: callId.toString(),
                  status: status,
                ),
              ],
            ),
          );
          break;
        case 'tool_call_update':
          final title = update?['title'] ?? 'Tool';
          final status = update?['status'] ?? 'completed';
          final output = update?['output'] as String?;
          final callId = update?['toolCallId']?.toString();

          if (callId != null) {
            _applySessionUpdate(sessionId, (s) {
              // Find message with this callId
              final index = s.history.indexWhere(
                (m) => m is ToolCallMessage && m.callId == callId,
              );
              if (index != -1) {
                final old = s.history[index] as ToolCallMessage;
                final updated = old.copyWith(status: status, output: output);
                final base = [...s.history];
                base[index] = updated;
                return s.copyWith(history: base);
              } else {
                // Fallback append
                return s.copyWith(
                  history: [
                    ...s.history,
                    ToolCallMessage(
                      id: const Uuid().v4(),
                      timestamp: DateTime.now(),
                      toolName: title,
                      callId: callId,
                      status: status,
                      output: output,
                    ),
                  ],
                );
              }
            });
          }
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

    if (adapter != null && activeSession.isConnected) {
      try {
        // Show processing indicator via statusMessage, NOT history
        _applySessionUpdate(
          currentId,
          (s) => s.copyWith(statusMessage: 'Processing...'),
        );

        final result = await adapter.prompt(input);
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
        _applySessionUpdate(currentId, (s) => s.copyWith(statusMessage: null));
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
      sessions: state.sessions.map((s) => s.id == id ? update(s) : s).toList(),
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
