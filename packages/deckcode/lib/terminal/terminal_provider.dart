import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:mime/mime.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:acp_client/acp_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/terminal/models/session.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/widgets/status_message.dart';
import 'package:deckcode/terminal/logic/agent_message_parser.dart';
import 'package:deckcode/terminal/logic/tool_executor.dart';
import 'package:uuid/uuid.dart';
import 'package:deckcode/usage/usage_provider.dart';
import 'package:deckcode/profiles/profile_provider.dart';
import 'package:deckcode/card_mode/suggestion_provider.dart';

part 'terminal_provider.g.dart';

@riverpod
class Terminal extends _$Terminal {
  final Map<String, AcpAgentClient> _adapters = {};
  final Map<String, LocalAcpClientHandler> _handlers = {};
  final Map<String, StreamSubscription<Map<String, dynamic>>> _subscriptions =
      {};
  final Map<String, Completer<String?>> _permissionWaiters = {};
  final Map<String, DateTime> _commandStartTimes = {};
  Timer? _saveDebouncer;
  final Map<String, String> _previousConversation = {};
  final Map<String, int> _promptGeneration = {};

  /// Bumped by every connect, per session: a connect that a later one has
  /// overtaken gives up instead of replacing the newer agent.
  final Map<String, int> _connectGen = {};

  @override
  TerminalState build() {
    ref.onDispose(() {
      _saveDebouncer?.cancel();
      for (final sub in _subscriptions.values) {
        unawaited(sub.cancel());
      }
      for (final adapter in _adapters.values) {
        unawaited(adapter.close());
      }
      _adapters.clear();
    });
    // Load on the next frame, so state isn't modified during build.
    Future.microtask(() => _load());

    // A fresh start has one session and nothing connected: whichever agent
    // is picked connects on first use. (It used to connect the local shell
    // here, and that could land after the picked agent and take its place.)
    final defaultSessionId = const Uuid().v4();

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
      if (!ref.mounted) return;
      final sessionsJson = prefs.getString('sessions_v2');
      final activeId = prefs.getString('active_session_id');

      if (sessionsJson != null) {
        final List<dynamic> decoded = jsonDecode(sessionsJson);
        final closed = <Session>[
          for (final json in decoded.whereType<Map<String, dynamic>>())
            if (json['closed'] == true) Session.fromJson(json),
        ];
        final sessions = decoded
            .where((json) => json['closed'] != true)
            .map((e) => Session.fromJson(e as Map<String, dynamic>))
            .toList();

        // Blank sessions from before they stopped being saved: drop them.
        sessions.removeWhere((s) => s.isBlank);
        state = state.copyWith(closedSessions: closed);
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
            activeSessionId: cleanSessions.any((s) => s.id == activeId)
                ? activeId!
                : (List.of(cleanSessions)
                        ..sort((a, b) => b.lastActive.compareTo(a.lastActive)))
                      .first
                      .id,
          );
        }
      }
    } catch (e) {
      print('Failed to load sessions: $e');
    }
  }

  void _save({bool immediate = false}) {
    _saveDebouncer?.cancel();
    if (immediate) {
      unawaited(_writeSessions());
    } else {
      _saveDebouncer = Timer(const Duration(seconds: 1), _writeSessions);
    }
  }

  Future<void> _writeSessions() async {
    try {
      final snapshot = state;
      // Only sessions something happened in are kept.
      final kept = snapshot.sessions.where((s) => !s.isBlank);
      final sessionsJson = jsonEncode([
        for (final session in kept) session.toJson(),
        for (final session in snapshot.closedSessions)
          {...session.toJson(), 'closed': true},
      ]);
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setString('sessions_v2', sessionsJson),
        prefs.setString('active_session_id', snapshot.activeSessionId),
      ]);
    } catch (e) {
      print('Failed to save sessions: $e');
    }
  }

  Session get activeSession =>
      state.sessions.firstWhere((s) => s.id == state.activeSessionId);

  Future<void> createSession(
    String name, {
    String? command,
    List<String> args = const [],
    String? workingDirectory,
  }) async {
    final cwd = workingDirectory ?? activeSession.workingDirectory;

    // A blank session in the same folder is already the new session: go to
    // it rather than starting another. Blank ones elsewhere are dropped.
    if (command == null) {
      final reuse = state.sessions
          .where((s) => s.isBlank && s.workingDirectory == cwd)
          .firstOrNull;
      if (reuse != null) {
        state = state.copyWith(activeSessionId: reuse.id);
        _dropBlank(except: reuse.id);
        return;
      }
    }

    final newId = const Uuid().v4();
    final newSession = Session(id: newId, name: name, workingDirectory: cwd);

    state = state.copyWith(
      sessions: [...state.sessions, newSession],
      activeSessionId: newId,
    );
    _dropBlank(except: newId);

    if (command != null) {
      final parts = AgentConfig.splitCommandLine(command);
      if (parts.isEmpty) return;
      await connect(
        parts.first,
        args: [...parts.skip(1), ...args],
        sessionId: newId,
      );
    }
  }

  void switchSession(String sessionId) {
    if (!state.sessions.any((s) => s.id == sessionId)) return;
    state = state.copyWith(activeSessionId: sessionId);
    // Leaving a session nothing happened in discards it.
    _dropBlank(except: sessionId);
    _save();
  }

  /// Removes blank sessions other than [except] (and never the active one),
  /// disconnecting any agent they had started.
  void _dropBlank({String? except}) {
    final drop = [
      for (final s in state.sessions)
        if (s.isBlank && s.id != except && s.id != state.activeSessionId) s.id,
    ];
    if (drop.isEmpty) return;
    for (final id in drop) {
      _disconnect(id);
    }
    state = state.copyWith(
      sessions: [
        for (final s in state.sessions)
          if (!drop.contains(s.id)) s,
      ],
    );
  }

  void reopenSession(String id) {
    final session = state.closedSessions.where((s) => s.id == id).firstOrNull;
    if (session == null) return;
    state = state.copyWith(
      sessions: [
        ...state.sessions,
        session.copyWith(
          connectionState: ConnectionState.disconnected,
          clearStatus: true,
        ),
      ],
      closedSessions: state.closedSessions.where((s) => s.id != id).toList(),
      activeSessionId: id,
    );
    _dropBlank(except: id);
    _save(immediate: true);
  }

  void deleteClosedSession(String id) {
    state = state.copyWith(
      closedSessions: state.closedSessions.where((s) => s.id != id).toList(),
    );
    _save(immediate: true);
  }

  void closeSession(String sessionId) {
    final closing = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (closing == null || (state.sessions.length == 1 && closing.isBlank)) {
      return;
    }
    _disconnect(sessionId);
    final remaining = state.sessions.where((s) => s.id != sessionId).toList();
    if (remaining.isEmpty) {
      remaining.add(
        Session(
          id: const Uuid().v4(),
          name: 'New session',
          workingDirectory: closing.workingDirectory,
        ),
      );
    }
    var activeId = state.activeSessionId;
    if (activeId == sessionId) {
      activeId = (List.of(
        remaining,
      )..sort((a, b) => b.lastActive.compareTo(a.lastActive))).first.id;
    }
    state = state.copyWith(
      sessions: remaining,
      activeSessionId: activeId,
      closedSessions: [...state.closedSessions, if (!closing.isBlank) closing],
    );
    _save(immediate: true);
  }

  void nameFirstPlay(String sessionId, String label) {
    final session = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (session != null && session.title == null) {
      _applySessionUpdate(
        sessionId,
        (s) => s.copyWith(title: _titleFrom(label)),
      );
    }
  }

  void selectAgent(String sessionId, String agentId) {
    _applySessionUpdate(sessionId, (s) => s.copyWith(selectedAgentId: agentId));
  }

  void setDraft(String sessionId, String text) {
    final session = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (session == null || session.draft == text) return;
    _applySessionUpdate(sessionId, (s) => s.copyWith(draft: text));
  }

  void renameSession(String sessionId, String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    _applySessionUpdate(sessionId, (s) => s.copyWith(title: trimmed));
  }

  /// Moves a session to another folder. A connected agent keeps the folder it
  /// started in, so this reconnects it.
  Future<void> setWorkingDirectory(String sessionId, String path) async {
    final session = state.sessions.firstWhere((s) => s.id == sessionId);
    if (session.workingDirectory == path) return;
    _applySessionUpdate(
      sessionId,
      (s) => s.copyWith(workingDirectory: path, clearAcpSession: true),
    );
    await _disconnect(sessionId);
    _applySessionUpdate(
      sessionId,
      (s) => s.copyWith(connectionState: ConnectionState.disconnected),
    );
  }

  Future<void> _disconnect(String sessionId) async {
    _previousConversation.remove(sessionId);
    _promptGeneration.update(sessionId, (n) => n + 1, ifAbsent: () => 1);
    final session = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    for (final m
        in session?.history.whereType<PermissionMessage>() ??
            const <PermissionMessage>[]) {
      if (m.isPending) resolvePermission(m.id, null);
    }
    _subscriptions.remove(sessionId)?.cancel();
    final adapter = _adapters.remove(sessionId);
    _handlers.remove(sessionId);
    await adapter?.close();
  }

  /// Connects a session to a configured agent.
  Future<void> connectAgent(AgentConfig agent, {String? sessionId}) => connect(
    agent.command,
    args: agent.args,
    env: agent.env,
    sessionId: sessionId,
    displayName: agent.name,
    agentKey: agent.id,
  );

  /// Starts [command] and speaks ACP to it. `local` and `demo` are built in.
  Future<void> connect(
    String command, {
    List<String> args = const [],
    Map<String, String> env = const {},
    String? sessionId,
    String? displayName,
    String? agentKey,
  }) async {
    final targetId = sessionId ?? state.activeSessionId;
    final label = displayName ?? command;
    final session = state.sessions.firstWhere((s) => s.id == targetId);
    final cwd = session.workingDirectory ?? Directory.current.path;

    _applySessionUpdate(
      targetId,
      (s) => s.copyWith(
        connectionState: ConnectionState.connecting,
        statusMessage: 'Starting $label',
        modes: const [],
        configOptions: const [],
        agentCommands: const [],
      ),
    );

    final gen = (_connectGen[targetId] ?? 0) + 1;
    _connectGen[targetId] = gen;
    await _disconnect(targetId);
    if (!ref.mounted ||
        _connectGen[targetId] != gen ||
        !state.sessions.any(
          (s) =>
              s.id == targetId &&
              s.workingDirectory == session.workingDirectory,
        )) {
      return;
    }

    final AcpAgentClient adapter;
    if (command == 'local') {
      adapter = LocalShellAdapter();
    } else if (command == 'demo') {
      adapter = DemoAgentAdapter();
    } else {
      final handler = LocalAcpClientHandler(
        workingDirectory: cwd,
        onPermission: (params) => _askPermission(targetId, params),
      );
      _handlers[targetId] = handler;
      adapter = AcpConnection(
        command: command,
        args: args,
        env: env,
        workingDirectory: cwd,
        handler: handler,
      );
    }
    _adapters[targetId] = adapter;
    var replaying = false;
    _subscriptions[targetId] = adapter.onUpdate.listen((message) {
      // session/load replays the transcript we already restored from disk.
      final update = (message['params'] as Map?)?['update'];
      if (replaying &&
          update is Map &&
          const {
            'user_message_chunk',
            'agent_message_chunk',
            'agent_thought_chunk',
            'tool_call',
            'tool_call_update',
            'plan',
          }.contains(update['sessionUpdate'])) {
        return;
      }
      if (ref.mounted && identical(_adapters[targetId], adapter)) {
        _onAgentMessage(targetId, message);
      }
    });

    try {
      final initResult = await adapter.initialize();
      if (_adapters[targetId] != adapter) return;
      final agentInfo = initResult['agentInfo'] as Map?;
      final agentName =
          displayName ?? agentInfo?['title'] ?? agentInfo?['name'] ?? command;

      _applySessionUpdate(
        targetId,
        (s) => s.copyWith(statusMessage: 'Opening a session with $agentName'),
      );

      final backendKey = agentKey ?? command;
      final sameAgent = session.acpAgentKey == backendKey;
      var restored = false;
      if (adapter is AcpConnection &&
          sameAgent &&
          session.acpSessionId != null) {
        replaying = true;
        try {
          restored = await adapter.restoreSession(
            session.acpSessionId!,
            cwd: cwd,
          );
        } finally {
          replaying = false;
        }
      }
      if (!restored) {
        await adapter.createSession(cwd: cwd);
        if (identical(_adapters[targetId], adapter) &&
            adapter is AcpConnection &&
            (sameAgent ||
                (session.acpAgentKey == null &&
                    session.activeAgentName == agentName))) {
          final context = _conversationContext(session.history);
          if (context.isNotEmpty) _previousConversation[targetId] = context;
        }
      }
      if (_adapters[targetId] != adapter) return;

      _applySessionUpdate(
        targetId,
        (s) => s.copyWith(
          connectionState: ConnectionState.connected,
          name: agentName,
          selectedAgentId:
              s.selectedAgentId ??
              agentKey ??
              (command == 'demo' || command == 'local' ? command : null),
          acpAgentKey: backendKey,
          acpSessionId: adapter.sessionId,
          activeAgentName: agentName,
          modes: adapter is AcpConnection ? adapter.modes : const [],
          currentModeId: adapter is AcpConnection
              ? adapter.currentModeId
              : null,
          configOptions: switch (adapter) {
            AcpConfigurable c => c.configOptions,
            _ => const [],
          },
          clearStatus: true,
        ),
      );

      if (adapter case final AcpConnection connection) {
        connection.exitCode?.then((code) {
          if (_adapters[targetId] != connection) return;
          _adapters.remove(targetId);
          _handlers.remove(targetId);
          _subscriptions.remove(targetId)?.cancel();
          final why = _lastMeaningfulLine(connection.recentStderr) ?? '';
          _applySessionUpdate(
            targetId,
            (s) => s.copyWith(
              connectionState: ConnectionState.error,
              clearStatus: true,
              history: [
                ...s.history,
                _system(
                  '$agentName stopped (exit $code)${why.isEmpty ? '' : ': $why'}',
                  StatusType.error,
                ),
              ],
            ),
          );
        });
      }
    } on AcpAuthRequired catch (e) {
      // Overtaken by a newer connect: that one owns the session now.
      if (_adapters[targetId] != adapter) return;
      await _disconnect(targetId);
      _reportSignIn(targetId, label, command, args, env, cwd, e);
    } catch (e) {
      if (_adapters[targetId] != adapter) return;
      final stderr = adapter is AcpConnection ? adapter.recentStderr : '';
      await _disconnect(targetId);
      final detail = _lastMeaningfulLine(stderr);
      _applySessionUpdate(
        targetId,
        (s) => s.copyWith(
          connectionState: ConnectionState.error,
          clearStatus: true,
          history: [
            ...s.history,
            _system(
              'Could not start $label: $e${detail == null ? '' : '\n$detail'}',
              StatusType.error,
            ),
          ],
        ),
      );
    }
  }

  void _onAgentMessage(String targetId, Map<String, dynamic> message) {
    Duration? thinkingDuration;
    final params = message['params'] as Map<String, dynamic>?;
    final update = params?['update'] as Map<String, dynamic>?;

    if (update?['sessionUpdate'] == 'agent_message_chunk') {
      final text = (update?['content'] as Map?)?['text'] as String?;
      if (text != null && text.isNotEmpty) {
        ref.read(usageProvider.notifier).trackAgentMessage(text);
      }
      final startTime = _commandStartTimes.remove(targetId);
      if (startTime != null) {
        thinkingDuration = DateTime.now().difference(startTime);
      }
    }

    final handler = _handlers[targetId];
    _applySessionUpdate(
      targetId,
      (s) => AgentMessageParser.process(
        s,
        message,
        thinkingDuration: thinkingDuration,
        resolveTerminal: handler?.terminalText,
      ),
    );
  }

  /// Shows a permission slip in the feed and waits for the user's choice.
  Future<String?> _askPermission(String targetId, Map<String, dynamic> params) {
    final toolCall = (params['toolCall'] as Map?)?.cast<String, dynamic>();
    final options = [
      for (final o in (params['options'] as List?) ?? const [])
        if (o is Map && o['optionId'] != null)
          PermissionOption(
            id: '${o['optionId']}',
            name: '${o['name'] ?? o['optionId']}',
            kind: '${o['kind'] ?? ''}',
          ),
    ];
    final callId = toolCall?['toolCallId']?.toString();
    String? title = toolCall?['title']?.toString();
    if (title == null && callId != null) {
      title = state.sessions
          .firstWhere((s) => s.id == targetId)
          .history
          .whereType<ToolCallMessage>()
          .where((m) => m.callId == callId)
          .firstOrNull
          ?.toolName;
    }

    final message = PermissionMessage(
      id: const Uuid().v4(),
      timestamp: DateTime.now(),
      title: title ?? 'Run a tool',
      detail: AgentMessageParser.toolOutput(toolCall),
      options: options,
    );
    final completer = Completer<String?>();
    _permissionWaiters[message.id] = completer;
    _applySessionUpdate(
      targetId,
      (s) => s.copyWith(history: [...s.history, message]),
    );
    return completer.future;
  }

  /// Answers a permission slip. A `null` [optionId] dismisses it.
  void resolvePermission(String messageId, String? optionId) {
    final completer = _permissionWaiters.remove(messageId);
    for (final s in state.sessions) {
      final index = s.history.indexWhere((m) => m.id == messageId);
      if (index == -1) continue;
      final message = s.history[index];
      if (message is! PermissionMessage || message.isResolved) break;
      _applySessionUpdate(s.id, (session) {
        final history = [...session.history];
        history[index] = message.resolve(optionId);
        return session.copyWith(history: history);
      });
      break;
    }
    if (completer != null && !completer.isCompleted) {
      completer.complete(optionId);
    }
  }

  /// Answers the active session's pending slip with the first option of
  /// [kind] (`allow_once`, `allow_always`, `reject_once`).
  bool answerPendingPermission(String kind) {
    final pending = activeSession.pendingPermission;
    if (pending == null) return false;
    final option = pending.options.where((o) => o.kind == kind).firstOrNull;
    if (option == null) return false;
    resolvePermission(pending.id, option.id);
    return true;
  }

  Future<void> setConfigOption(String optionId, String value) async {
    final id = state.activeSessionId;
    if (_adapters[id] case final AcpConfigurable adapter) {
      await _setConfigOption(id, adapter, optionId, value);
    }
  }

  Future<void> _setConfigOption(
    String id,
    AcpConfigurable adapter,
    String optionId,
    String value,
  ) async {
    final previous = activeSession.configOptions;
    _applySessionUpdate(
      id,
      (s) => s.copyWith(
        configOptions: [
          for (final o in s.configOptions)
            o.id == optionId ? o.withValue(value) : o,
        ],
      ),
    );
    try {
      await adapter.setConfigOption(optionId, value);
      if (!ref.mounted) return;
      _applySessionUpdate(
        id,
        (s) => s.copyWith(configOptions: adapter.configOptions),
      );
    } catch (e) {
      if (!ref.mounted) return;
      _applySessionUpdate(
        id,
        (s) => s.copyWith(
          configOptions: previous,
          history: [
            ...s.history,
            _system('Could not change that setting: $e', StatusType.error),
          ],
        ),
      );
    }
  }

  Future<void> setMode(String modeId) async {
    final id = state.activeSessionId;
    final adapter = _adapters[id];
    if (adapter is! AcpConnection) return;
    final previous = activeSession.currentModeId;
    _applySessionUpdate(id, (s) => s.copyWith(currentModeId: modeId));
    try {
      await adapter.setMode(modeId);
    } catch (e) {
      _applySessionUpdate(
        id,
        (s) => s.copyWith(
          currentModeId: previous,
          history: [
            ...s.history,
            _system('Could not switch mode: $e', StatusType.error),
          ],
        ),
      );
    }
  }

  void _reportSignIn(
    String targetId,
    String label,
    String command,
    List<String> args,
    Map<String, String> env,
    String cwd,
    AcpAuthRequired error,
  ) {
    final terminal = error.methods
        .where((m) => m.type == 'terminal')
        .firstOrNull;
    String text;
    if (terminal != null && Platform.isMacOS) {
      // Keep the launcher (e.g. `npx -y <package>`) and swap in the login args.
      final launcher = command == 'npx' && args.length >= 2
          ? args.take(2).toList()
          : <String>[];
      final line = [
        'cd ${_shellQuote(cwd)} &&',
        for (final e in {...env, ...terminal.env}.entries)
          '${e.key}=${_shellQuote(e.value)}',
        _shellQuote(command),
        ...[...launcher, ...terminal.args].map(_shellQuote),
      ].join(' ');
      final script = line.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
      Process.run('osascript', [
        '-e',
        'tell application "Terminal" to do script "$script"',
        '-e',
        'tell application "Terminal" to activate',
      ]);
      text =
          '$label needs you to sign in. Finish in the Terminal window that '
          'just opened, then play again.';
    } else {
      final ways = error.methods
          .map(
            (m) =>
                m.description == null ? m.name : '${m.name}: ${m.description}',
          )
          .join('\n');
      text =
          '$label needs you to sign in before it can work.'
          '${ways.isEmpty ? '' : '\n$ways'}';
    }
    _applySessionUpdate(
      targetId,
      (s) => s.copyWith(
        connectionState: ConnectionState.error,
        clearStatus: true,
        history: [...s.history, _system(text, StatusType.warning)],
      ),
    );
  }

  static String _shellQuote(String s) => RegExp(r'^[\w@%+=:,./-]+$').hasMatch(s)
      ? s
      : "'${s.replaceAll("'", r"'\''")}'";

  static String? _lastMeaningfulLine(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    return lines.isEmpty ? null : lines.last;
  }

  SystemMessage _system(
    String text,
    StatusType type, {
    bool endsTurnEarly = false,
  }) => SystemMessage(
    id: const Uuid().v4(),
    timestamp: DateTime.now(),
    text: text,
    type: type,
    endsTurnEarly: endsTurnEarly,
  );

  Future<void> cancelActive({String? sessionId}) async {
    final currentId = sessionId ?? state.activeSessionId;
    final session = state.sessions.where((s) => s.id == currentId).firstOrNull;
    if (session == null) return;
    for (final m in session.history.whereType<PermissionMessage>()) {
      if (m.isPending) resolvePermission(m.id, null);
    }
    _promptGeneration.update(currentId, (n) => n + 1, ifAbsent: () => 1);
    final interrupted = _commandStartTimes.remove(currentId) != null;
    _applySessionUpdate(
      currentId,
      (s) => s.copyWith(
        clearStatus: true,
        history: interrupted
            ? [
                ...s.history,
                _system('Stopped.', StatusType.warning, endsTurnEarly: true),
              ]
            : s.history,
      ),
    );
    await _adapters[currentId]?.cancel();
  }

  /// Returns `false` when the turn could not run or ended in an error.
  Future<bool> submitCommand(
    String input, {
    List<String> imagePaths = const [],
    String? displayText,
    String? sessionId,
    PlayedHand? hand,
    int activeRules = 0,
  }) async {
    final currentId = sessionId ?? state.activeSessionId;
    final session = state.sessions.where((s) => s.id == currentId).firstOrNull;
    if (session == null) return false;
    final adapter = _adapters[currentId];
    final generation = (_promptGeneration[currentId] ?? 0) + 1;
    _promptGeneration[currentId] = generation;
    bool current() =>
        ref.mounted &&
        _promptGeneration[currentId] == generation &&
        identical(_adapters[currentId], adapter);
    var promptText = input;

    // Slash commands the agent advertises go straight to the agent.
    final agentCommand = input.startsWith('/')
        ? input.substring(1).split(' ').first
        : null;
    final isAgentCommand =
        agentCommand != null && session.agentCommands.contains(agentCommand);

    if (input.startsWith('/') && !isAgentCommand) {
      final parts = input.split(' ');
      final cmd = parts.first.toLowerCase();
      final argsStr = parts.length > 1
          ? input.substring(cmd.length).trim()
          : '';

      switch (cmd) {
        case '/connect':
          await createSession('Remote ($argsStr)', command: argsStr);
          return true;

        case '/new':
          // Start a new chat
          await createSession('New Session');
          return true;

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
                session.workingDirectory ?? Directory.current.path,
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
          return true;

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
          return true;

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
          return true;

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
          return true;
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
            session.workingDirectory ?? Directory.current.path;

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
      return true;
    }

    // Context Injection for @file mentions

    for (final match in mentions) {
      final path = match.group(1);
      if (path != null) {
        try {
          var fullPath = path;
          // Resolve relative paths if working directory is known
          if (!path.startsWith('/') && session.workingDirectory != null) {
            // Simple path join handling
            final wd = session.workingDirectory!;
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
          if (!folderPath.startsWith('/') && session.workingDirectory != null) {
            final wd = session.workingDirectory!;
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
        final wd = session.workingDirectory ?? Directory.current.path;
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

    if (!current()) return false;
    // Echo user input with images
    _applySessionUpdate(
      currentId,
      (s) => s.copyWith(
        title: s.title ?? _titleFrom(displayText ?? input),
        history: [
          ...s.history,
          UserMessage(
            id: const Uuid().v4(),
            timestamp: DateTime.now(),
            text: displayText ?? input,
            imagePaths: imagePaths,
            hand: hand,
            activeRules: activeRules,
          ),
        ],
      ),
    );

    ref.read(usageProvider.notifier).trackUserMessage(input);

    // Record start time
    _commandStartTimes[currentId] = DateTime.now();

    if (adapter != null &&
        session.isConnected &&
        identical(_adapters[currentId], adapter)) {
      var ok = true;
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
                'data': base64Image,
                'mimeType': mimeType,
              });
            }
          }
        }

        // Inject system prompt from active profile
        var finalPrompt = promptText;
        await ref.read(profileProvider.notifier).ready;
        if (!current()) return false;
        final activeProfile = ref.read(profileProvider).activeProfile;
        if (adapter is! LocalShellAdapter &&
            activeProfile != null &&
            !session.history.any((m) => m is UserMessage)) {
          // Only prepend system prompt at the start of conversation
          finalPrompt =
              '[System: ${activeProfile.systemPrompt}]\n\n$promptText';
        }

        if (!current()) return false;
        final context = _previousConversation[currentId];
        if (context != null) {
          finalPrompt =
              'Previous conversation in this session:\n$context\n\nCurrent request:\n$finalPrompt';
        }
        final result = await adapter.prompt(finalPrompt, images: images);
        if (!current()) return false;
        _previousConversation.remove(currentId);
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

        ok = stopReason == 'end_turn';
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
                  endsTurnEarly: true,
                ),
              ],
            ),
          );
        } else if (stopReason != 'end_turn') {
          final reason = switch (stopReason) {
            'cancelled' => 'Stopped.',
            'max_tokens' => 'The agent ran out of tokens for this turn.',
            'max_turn_requests' =>
              'The agent hit its step limit for this turn.',
            'refusal' => 'The agent declined this request.',
            _ => 'Turn ended: $stopReason',
          };
          _applySessionUpdate(
            currentId,
            (s) => s.copyWith(
              history: [
                ...s.history,
                _system(reason, StatusType.warning, endsTurnEarly: true),
              ],
            ),
          );
        }
      } on AcpError catch (e) {
        if (!current()) return false;
        ok = false;
        final name = session.activeAgentName ?? 'The agent';
        final text = e.code == AcpError.authRequired
            ? '$name needs you to sign in. Run its login command in the '
                  'terminal (press `), then play again.'
            : '$name: ${e.message}';
        _applySessionUpdate(
          currentId,
          (s) => s.copyWith(
            history: [
              ...s.history,
              _system(text, StatusType.error, endsTurnEarly: true),
            ],
          ),
        );
      } catch (e) {
        if (!current()) return false;
        ok = false;
        _applySessionUpdate(
          currentId,
          (s) => s.copyWith(
            history: [
              ...s.history,
              _system('$e', StatusType.error, endsTurnEarly: true),
            ],
          ),
        );
      } finally {
        if (current()) {
          _commandStartTimes.remove(currentId);
          _applySessionUpdate(currentId, (s) => s.copyWith(clearStatus: true));
        }
      }
      return ok;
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
              type: StatusType.error,
              endsTurnEarly: true,
            ),
          ],
        ),
      );
    }
    return false;
  }

  static String _conversationContext(List<ChatMessage> history) {
    const maxChars = 16000;
    var remaining = maxChars;
    final lines = <String>[];
    for (final message in history.reversed) {
      final line = switch (message) {
        UserMessage(:final text) => 'User: $text',
        AgentMessage(:final text) => 'Agent: $text',
        _ => '',
      };
      if (line.isEmpty) continue;
      lines.add(
        line.length <= remaining
            ? line
            : line.substring(line.length - remaining),
      );
      remaining -= lines.last.length + 1;
      if (remaining <= 0) break;
    }
    return lines.reversed.join('\n');
  }

  static String? _titleFrom(String input) {
    final line = input.trim().split('\n').first.trim();
    if (line.isEmpty) return null;
    return line.length <= 48 ? line : '${line.substring(0, 47).trimRight()}…';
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

  final List<Session> closedSessions;
  const TerminalState({
    required this.sessions,
    required this.activeSessionId,
    this.closedSessions = const [],
  });

  TerminalState copyWith({
    List<Session>? sessions,
    List<Session>? closedSessions,
    String? activeSessionId,
  }) {
    return TerminalState(
      sessions: sessions ?? this.sessions,
      closedSessions: closedSessions ?? this.closedSessions,
      activeSessionId: activeSessionId ?? this.activeSessionId,
    );
  }
}
