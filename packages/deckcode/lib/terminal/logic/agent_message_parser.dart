import 'package:acp_client/acp_client.dart' show AcpConfigOption;
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/models/session.dart';
import 'package:uuid/uuid.dart';

class AgentMessageParser {
  static Session process(
    Session session,
    Map<String, dynamic> message, {
    Duration? thinkingDuration,
    String? Function(String terminalId)? resolveTerminal,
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
          final text = (update?['content'] as Map?)?['text'] as String?;
          if (text != null && text.isNotEmpty) {
            final now = DateTime.now();
            final history = [...newState.history];
            if (history.isNotEmpty && history.last is ThoughtMessage) {
              history.last = (history.last as ThoughtMessage).append(text, now);
            } else if (text.trim().isNotEmpty) {
              history.add(
                ThoughtMessage(
                  id: const Uuid().v4(),
                  timestamp: now,
                  text: text.trimLeft(),
                  updatedAt: now,
                ),
              );
            }
            newState = newState.copyWith(
              history: history,
              statusMessage: 'Thinking',
            );
          }
          break;
        case 'plan':
          final entries = update?['entries'] as List?;
          if (entries != null) {
            final items = [
              for (final e in entries)
                if (e is Map && e['content'] != null)
                  switch (e['status']) {
                    'completed' => '[x] ${e['content']}',
                    'in_progress' => '[>] ${e['content']}',
                    _ => '${e['content']}',
                  },
            ];
            // A plan update replaces the whole plan for the current turn.
            final history = [...newState.history];
            final lastUser = history.lastIndexWhere((m) => m is UserMessage);
            final existing = history.lastIndexWhere((m) => m is PlanMessage);
            if (existing != -1 && existing > lastUser) {
              final old = history[existing] as PlanMessage;
              history[existing] = old.copyWith(items: items);
              newState = newState.copyWith(history: history);
            } else if (items.isNotEmpty) {
              newState = newState.copyWith(
                history: [
                  ...history,
                  PlanMessage(
                    id: const Uuid().v4(),
                    timestamp: DateTime.now(),
                    items: items,
                  ),
                ],
              );
            }
          }
          break;
        case 'tool_call':
          final title = update?['title']?.toString() ?? 'Tool';
          final status = _toolStatus(update) ?? ToolCallStatus.fromJson(null);
          final callId = update?['toolCallId'] ?? const Uuid().v4();
          final output = toolOutput(update, resolveTerminal: resolveTerminal);

          final existing = _callIndex(newState.history, callId.toString());
          if (existing != -1) {
            final base = [...newState.history];
            base[existing] = (base[existing] as ToolCallMessage).copyWith(
              toolName: title,
              kind: update?['kind']?.toString(),
              command: _command(update),
              status: status,
              output: output,
            );
            newState = newState.copyWith(history: base);
            break;
          }

          newState = newState.copyWith(
            history: [
              ...newState.history,
              ToolCallMessage(
                id: const Uuid().v4(),
                timestamp: DateTime.now(),
                toolName: title,
                kind: update?['kind']?.toString(),
                command: _command(update),
                callId: callId.toString(),
                status: status,
                output: output,
              ),
            ],
          );
          break;
        case 'tool_call_update':
          final title = update?['title']?.toString();
          final status = _toolStatus(update);
          final output = toolOutput(update, resolveTerminal: resolveTerminal);
          final callId = update?['toolCallId']?.toString();

          if (callId != null) {
            final index = _callIndex(newState.history, callId);
            if (index != -1) {
              final old = newState.history[index] as ToolCallMessage;
              final updated = old.copyWith(
                toolName: title,
                kind: update?['kind']?.toString(),
                command: _command(update),
                status: status,
                output: output,
              );
              final base = [...newState.history];
              base[index] = updated;
              newState = newState.copyWith(history: base);
            } else {
              newState = newState.copyWith(
                history: [
                  ...newState.history,
                  ToolCallMessage(
                    id: const Uuid().v4(),
                    timestamp: DateTime.now(),
                    toolName: title ?? 'Tool',
                    kind: update?['kind']?.toString(),
                    command: _command(update),
                    callId: callId,
                    status: status ?? ToolCallStatus.running,
                    output: output,
                  ),
                ],
              );
            }
          }
          break;
        case 'config_option_update':
          newState = newState.copyWith(
            configOptions: AcpConfigOption.parseList(update?['configOptions']),
          );
          break;
        case 'current_mode_update':
          final modeId = update?['currentModeId']?.toString();
          if (modeId != null) {
            newState = newState.copyWith(currentModeId: modeId);
          }
          break;
        case 'available_commands_update':
          final commands = update?['availableCommands'] as List?;
          if (commands != null) {
            newState = newState.copyWith(
              agentCommands: [
                for (final c in commands)
                  if (c is Map && c['name'] != null) '${c['name']}',
              ],
            );
          }
          break;
      }
    }

    return newState;
  }

  static int _callIndex(List<ChatMessage> history, String id) {
    for (var i = history.length - 1; i >= 0; i--) {
      final message = history[i];
      if (message is UserMessage) break;
      if (message is ToolCallMessage && message.callId == id) return i;
    }
    return -1;
  }

  static String? _command(Map<String, dynamic>? update) {
    final input = update?['rawInput'];
    if (input is! Map) return null;
    final command = input['command'] ?? input['cmd'];
    return command is String && command.trim().isNotEmpty
        ? command.trim()
        : null;
  }

  static ToolCallStatus? _toolStatus(Map<String, dynamic>? update) {
    final output = update?['rawOutput'];
    if (output is Map) {
      final code = output['exitCode'] ?? output['exit_code'];
      if (code is int && code != 0) return ToolCallStatus.failed;
    }
    final status = update?['status'];
    return status == null ? null : ToolCallStatus.fromJson(status);
  }

  /// Flattens an ACP tool call's `content` (text, diffs, terminals) into the
  /// text shown under the tool call. Returns `null` when there is nothing new.
  static String? toolOutput(
    Map<String, dynamic>? update, {
    String? Function(String terminalId)? resolveTerminal,
  }) {
    if (update == null) return null;
    final legacy = update['output'];
    if (legacy is String) return legacy;

    final content = update['content'];
    if (content is! List || content.isEmpty) {
      final raw = update['rawOutput'];
      if (raw is String && raw.isNotEmpty) return raw;
      if (raw is Map) {
        final text = raw['output'] ?? raw['stdout'] ?? raw['content'];
        if (text is String && text.isNotEmpty) return text;
      }
      return null;
    }

    final parts = <String>[];
    for (final item in content) {
      if (item is! Map) continue;
      switch (item['type']) {
        case 'content':
          final block = item['content'];
          if (block is Map && block['type'] == 'text') {
            final text = block['text']?.toString() ?? '';
            if (text.trim().isNotEmpty) parts.add(text);
          } else if (block is Map && block['type'] == 'resource_link') {
            parts.add('${block['name'] ?? block['uri']}');
          }
        case 'diff':
          parts.add(
            unifiedDiff(
              path: item['path']?.toString() ?? 'file',
              oldText: item['oldText']?.toString(),
              newText: item['newText']?.toString() ?? '',
            ),
          );
        case 'terminal':
          final id = item['terminalId']?.toString();
          final text = id == null ? null : resolveTerminal?.call(id);
          if (text != null && text.trim().isNotEmpty) parts.add(text);
      }
    }
    return parts.isEmpty ? null : parts.join('\n\n');
  }

  /// A compact diff: the changed region between [oldText] and [newText] with
  /// up to two lines of context, prefixed `-`/`+` like `git diff`.
  static String unifiedDiff({
    required String path,
    required String? oldText,
    required String newText,
  }) {
    final before = oldText == null ? <String>[] : oldText.split('\n');
    final after = newText.split('\n');
    var start = 0;
    while (start < before.length &&
        start < after.length &&
        before[start] == after[start]) {
      start++;
    }
    var endBefore = before.length;
    var endAfter = after.length;
    while (endBefore > start &&
        endAfter > start &&
        before[endBefore - 1] == after[endAfter - 1]) {
      endBefore--;
      endAfter--;
    }

    const context = 2;
    const maxLines = 80;
    final out = <String>[
      oldText == null ? '+++ $path (new file)' : '--- $path',
    ];
    final ctxStart = (start - context).clamp(0, before.length);
    for (var i = ctxStart; i < start; i++) {
      out.add('  ${before[i]}');
    }
    for (var i = start; i < endBefore; i++) {
      out.add('- ${before[i]}');
    }
    for (var i = start; i < endAfter; i++) {
      out.add('+ ${after[i]}');
    }
    final ctxEnd = (endAfter + context).clamp(0, after.length);
    for (var i = endAfter; i < ctxEnd; i++) {
      out.add('  ${after[i]}');
    }
    if (out.length > maxLines) {
      final hidden = out.length - maxLines;
      return [...out.take(maxLines), '… $hidden more lines'].join('\n');
    }
    return out.join('\n');
  }
}
