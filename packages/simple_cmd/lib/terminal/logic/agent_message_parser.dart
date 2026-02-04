import 'package:simple_cmd/terminal/models/chat_message.dart';
import 'package:simple_cmd/terminal/models/session.dart';
import 'package:simple_cmd/terminal/widgets/status_message.dart';
import 'package:uuid/uuid.dart';

class AgentMessageParser {
  static Session process(
    Session session,
    Map<String, dynamic> message, {
    Duration? thinkingDuration,
  }) {
    var newState = session;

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
              // Clear thinking status when we start receiving text
              final last = newState.history.isNotEmpty
                  ? newState.history.last
                  : null;
              if (last is AgentMessage) {
                // Update last message
                final updated = AgentMessage(
                  id: last.id,
                  timestamp: last.timestamp,
                  text: last.text + text,
                  agentName: last.agentName,
                  thinkingDuration: last.thinkingDuration, // Preserve existing
                );
                newState = newState.copyWith(
                  history: [
                    ...newState.history.sublist(0, newState.history.length - 1),
                    updated,
                  ],
                  clearStatus: true,
                );
              } else {
                newState = newState.copyWith(
                  history: [
                    ...newState.history,
                    AgentMessage(
                      id: const Uuid().v4(),
                      timestamp: DateTime.now(),
                      text: text,
                      agentName: newState.activeAgentName ?? 'Agent',
                      thinkingDuration: thinkingDuration, // Apply here
                    ),
                  ],
                  clearStatus: true,
                );
              }
            }
          }
          break;
        case 'agent_status':
        case 'agent_status_progress':
          final content = update?['content'] as Map<String, dynamic>?;
          if (content?['type'] == 'text') {
            var text = content?['text'] as String?;
            if (text != null && text.isNotEmpty) {
              // Handle workdir updates specially
              if (text.trim().toLowerCase().startsWith('workdir:')) {
                final path = text.trim().substring(8).trim();
                newState = newState.copyWith(workingDirectory: path);
                return newState;
              }

              // Aggressive noise filtering
              final ignoredPrefixes = [
                '--------',
                // 'workdir:', // Handled above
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
              )) {
                return newState;
              }

              // Use SystemMessage for status
              final isProgress = updateType == 'agent_status_progress';
              final isError = text.toLowerCase().contains('error');
              final type = isError ? StatusType.error : StatusType.info;

              // Try to merge with previous SystemMessage to reduce spam
              if (newState.history.isNotEmpty &&
                  newState.history.last is SystemMessage) {
                final last = newState.history.last as SystemMessage;

                // SMART MERGE: Reconnecting
                final isReconnect = text.contains('Reconnecting');
                if (isReconnect && last.text.contains('Reconnecting')) {
                  newState = newState.copyWith(
                    history: [
                      ...newState.history.sublist(
                        0,
                        newState.history.length - 1,
                      ),
                      SystemMessage(
                        id: last.id,
                        timestamp: DateTime.now(),
                        text: text,
                        type: type,
                      ),
                    ],
                    clearStatus: isError,
                  );
                  return newState;
                }

                // If progress or mcp startup, replace entirely if it looks like an update
                if (isProgress &&
                    (last.text.contains('Running') ||
                        last.text.contains('mcp:'))) {
                  newState = newState.copyWith(
                    history: [
                      ...newState.history.sublist(
                        0,
                        newState.history.length - 1,
                      ),
                      SystemMessage(
                        id: last.id,
                        timestamp: DateTime.now(),
                        text: text,
                        type: type,
                      ),
                    ],
                    clearStatus: isError,
                  );
                  return newState;
                }

                // If matching type, append pattern, but check gap
                final gap = DateTime.now().difference(last.timestamp);
                if (last.type == type && gap.inSeconds < 5) {
                  newState = newState.copyWith(
                    history: [
                      ...newState.history.sublist(
                        0,
                        newState.history.length - 1,
                      ),
                      SystemMessage(
                        id: last.id,
                        timestamp: last.timestamp,
                        text: '${last.text}\n$text',
                        type: type,
                      ),
                    ],
                    clearStatus: isError,
                  );
                  return newState;
                }
              }

              newState = newState.copyWith(
                history: [
                  ...newState.history,
                  SystemMessage(
                    id: const Uuid().v4(),
                    timestamp: DateTime.now(),
                    text: text,
                    type: type,
                  ),
                ],
                statusMessage: isError ? null : newState.statusMessage,
                clearStatus: isError,
              );
            }
          }
          break;
        case 'agent_thought_chunk':
          break;
        case 'plan':
          final entries = update?['entries'] as List?;
          if (entries != null && entries.isNotEmpty) {
            final items = entries.map((e) => e['content'] as String).toList();
            newState = newState.copyWith(
              history: [
                ...newState.history,
                PlanMessage(
                  id: const Uuid().v4(),
                  timestamp: DateTime.now(),
                  items: items,
                ),
              ],
            );
          }
          break;
        case 'tool_call':
          final title = update?['title'] ?? 'Tool';
          final statusStr = update?['status'] as String? ?? 'running';
          final status = ToolCallStatus.fromJson(statusStr);
          final callId = update?['toolCallId'] ?? const Uuid().v4();

          newState = newState.copyWith(
            history: [
              ...newState.history,
              ToolCallMessage(
                id: const Uuid().v4(),
                timestamp: DateTime.now(),
                toolName: title,
                callId: callId.toString(),
                status: status,
              ),
            ],
          );
          break;
        case 'tool_call_update':
          final title = update?['title'] ?? 'Tool';
          final statusStr = update?['status'] as String? ?? 'completed';
          final status = ToolCallStatus.fromJson(statusStr);
          final output = update?['output'] as String?;
          final callId = update?['toolCallId']?.toString();

          if (callId != null) {
            // Find message with this callId
            final index = newState.history.indexWhere(
              (m) => m is ToolCallMessage && m.callId == callId,
            );
            if (index != -1) {
              final old = newState.history[index] as ToolCallMessage;
              final updated = old.copyWith(status: status, output: output);
              final base = [...newState.history];
              base[index] = updated;
              newState = newState.copyWith(history: base);
            } else {
              // Fallback append
              newState = newState.copyWith(
                history: [
                  ...newState.history,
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
          }
          break;
      }
    }

    return newState;
  }
}
