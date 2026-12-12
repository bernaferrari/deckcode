import 'shell_entry.dart';
import '../../card_mode/pending_work.dart';
import 'package:acp_client/acp_client.dart' show AcpConfigOption, AcpMode;
import 'package:equatable/equatable.dart';
import 'package:deckcode/terminal/models/chat_message.dart';

enum ConnectionState { disconnected, connecting, connected, error }

/// Extension for user-friendly connection state display
extension ConnectionStateX on ConnectionState {
  String get displayName {
    switch (this) {
      case ConnectionState.disconnected:
        return 'Disconnected';
      case ConnectionState.connecting:
        return 'Connecting...';
      case ConnectionState.connected:
        return 'Connected';
      case ConnectionState.error:
        return 'Error';
    }
  }

  bool get isActive =>
      this == ConnectionState.connected || this == ConnectionState.connecting;
}

class Session extends Equatable {
  final String id;
  final String name;
  final ConnectionState connectionState;
  final List<ChatMessage> history;
  final String? activeAgentName;
  final String? selectedAgentId;
  final String? acpSessionId;
  final String? acpAgentKey;
  final String? statusMessage;
  final DateTime lastActive;
  final String? workingDirectory;

  /// What the session is about, taken from its first prompt.
  final String? title;
  final String draft;
  final PendingWork pending;
  int get stagedCards => pending.selected;
  int get queuedCount => pending.queue.length;
  final bool agentRunning;
  final bool hasShellWork;
  final bool rememberShell;
  final List<ShellEntry> shellHistory;

  /// Modes the connected agent offers (live only, not persisted).
  final List<AcpMode> modes;
  final String? currentModeId;

  /// Slash commands the connected agent advertises (live only).
  final List<String> agentCommands;

  /// Settings the connected agent lets you change, like its model (live only).
  final List<AcpConfigOption> configOptions;

  Session({
    required this.id,
    required this.name,
    this.connectionState = ConnectionState.disconnected,
    this.history = const [],
    this.activeAgentName,
    this.selectedAgentId,
    this.acpSessionId,
    this.acpAgentKey,
    this.statusMessage,
    DateTime? lastActive,
    this.workingDirectory,
    this.title,
    this.draft = '',
    this.pending = const PendingWork(),
    this.agentRunning = false,
    this.hasShellWork = false,
    this.rememberShell = false,
    this.shellHistory = const [],
    this.modes = const [],
    this.currentModeId,
    this.agentCommands = const [],
    this.configOptions = const [],
  }) : lastActive = lastActive ?? DateTime.now();

  bool get isConnected => connectionState == ConnectionState.connected;

  bool get isBlank => !hasTransientWork && !hasConversation;
  bool get hasTransientWork =>
      agentRunning || stagedCards > 0 || queuedCount > 0 || hasShellWork;
  bool get hasConversation =>
      shellHistory.isNotEmpty ||
      title != null ||
      draft.trim().isNotEmpty ||
      history.any((m) => m is UserMessage);

  /// The label shown for this session in lists.
  String get displayTitle => stripRuleCount(
    title ??
        (draft.trim().isNotEmpty
            ? 'Draft: ${draft.trim().split('\n').first}'
            : stagedCards > 0
            ? 'Draft · $stagedCards ${stagedCards == 1 ? "card" : "cards"}'
            : hasShellWork || shellHistory.isNotEmpty
            ? 'Terminal'
            : history.isEmpty
            ? 'New session'
            : name),
  ).replaceFirst(_contextSuffix, '');

  /// The permission request the agent is currently waiting on, if any.
  PermissionMessage? get pendingPermission {
    for (final m in history.reversed) {
      if (m is PermissionMessage && m.isPending) return m;
    }
    return null;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    connectionState,
    history,
    activeAgentName,
    selectedAgentId,
    acpSessionId,
    acpAgentKey,
    statusMessage,
    workingDirectory,
    title,
    draft,
    pending,
    agentRunning,
    hasShellWork,
    rememberShell,
    shellHistory,
    modes,
    currentModeId,
    agentCommands,
    configOptions,
  ];

  Session copyWith({
    String? name,
    ConnectionState? connectionState,
    List<ChatMessage>? history,
    String? activeAgentName,
    String? selectedAgentId,
    String? acpSessionId,
    String? acpAgentKey,
    bool clearAcpSession = false,
    String? statusMessage,
    bool clearStatus = false,
    DateTime? lastActive,
    String? workingDirectory,
    String? title,
    String? draft,
    PendingWork? pending,
    bool? agentRunning,
    bool? hasShellWork,
    bool? rememberShell,
    List<ShellEntry>? shellHistory,
    List<AcpMode>? modes,
    String? currentModeId,
    List<String>? agentCommands,
    List<AcpConfigOption>? configOptions,
  }) {
    return Session(
      id: id,
      name: name ?? this.name,
      connectionState: connectionState ?? this.connectionState,
      history: history ?? this.history,
      activeAgentName: activeAgentName ?? this.activeAgentName,
      selectedAgentId: selectedAgentId ?? this.selectedAgentId,
      acpSessionId: clearAcpSession ? null : acpSessionId ?? this.acpSessionId,
      acpAgentKey: clearAcpSession ? null : acpAgentKey ?? this.acpAgentKey,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      lastActive: lastActive ?? this.lastActive,
      workingDirectory: workingDirectory ?? this.workingDirectory,
      title: title ?? this.title,
      draft: draft ?? this.draft,
      pending: pending ?? this.pending,
      agentRunning: agentRunning ?? this.agentRunning,
      hasShellWork: hasShellWork ?? this.hasShellWork,
      rememberShell: rememberShell ?? this.rememberShell,
      shellHistory: shellHistory ?? this.shellHistory,
      modes: modes ?? this.modes,
      currentModeId: currentModeId ?? this.currentModeId,
      agentCommands: agentCommands ?? this.agentCommands,
      configOptions: configOptions ?? this.configOptions,
    );
  }

  Map<String, dynamic> toJson({bool includeHistory = true}) => {
    'id': id,
    'name': name,
    'connectionState': connectionState.index,
    if (includeHistory) 'history': history.map((m) => m.toJson()).toList(),
    'activeAgentName': activeAgentName,
    'selectedAgentId': selectedAgentId,
    'acpSessionId': acpSessionId,
    'acpAgentKey': acpAgentKey,
    'statusMessage': statusMessage,
    'lastActive': lastActive.toIso8601String(),
    'workingDirectory': workingDirectory,
    'title': title,
    if (draft.isNotEmpty) 'draft': draft,
    if (rememberShell)
      'shellHistory': shellHistory.map((e) => e.toJson()).toList(),
    if (pending.hasSavedWork) 'pending': pending.toJson(),
  };

  /// No tool or permission from an interrupted turn can still complete here.
  List<ChatMessage> finishInterruptedTurn(SystemMessage end) {
    final result = [...history];
    final lastPrompt = result.lastIndexWhere((m) => m is UserMessage);
    for (var i = lastPrompt + 1; i < result.length; i++) {
      final m = result[i];
      if (m is ToolCallMessage && m.status == ToolCallStatus.running) {
        result[i] = m.copyWith(
          status: ToolCallStatus.failed,
          output: [
            if (m.output case final text?) text,
            'Final tool result unavailable.',
          ].join('\n'),
        );
      } else if (m is PermissionMessage && m.isPending) {
        result[i] = m.resolve(null);
      }
    }
    return result..add(end);
  }

  factory Session.fromJson(Map<String, dynamic> json) {
    final session = Session(
      id: json['id'] as String,
      name: json['name'] as String,
      connectionState:
          ConnectionState.values[json['connectionState'] as int? ?? 0],
      history: [
        for (final raw in json['history'] as List? ?? const [])
          switch (ChatMessage.fromJson(raw as Map<String, dynamic>)) {
            final PermissionMessage m when m.isPending => m.resolve(null),
            final m => m,
          },
      ],
      activeAgentName: json['activeAgentName'] as String?,
      selectedAgentId:
          json['selectedAgentId'] == 'local' ||
              (json['workingDirectory'] == null &&
                  json['selectedAgentId'] != null)
          ? 'demo'
          : json['selectedAgentId'] as String?,
      acpSessionId: json['acpSessionId'] as String?,
      acpAgentKey: json['acpAgentKey'] as String?,
      statusMessage: json['statusMessage'] as String?,
      lastActive: json['lastActive'] != null
          ? DateTime.parse(json['lastActive'] as String)
          : DateTime.now(),
      workingDirectory: json['workingDirectory'] as String?,
      title: json['title'] as String?,
      rememberShell: json['shellHistory'] is List,
      shellHistory: ShellEntry.restore(json['shellHistory']),
      pending: PendingWork.restore(json['pending']),
      draft: json['draft'] as String? ?? '',
    );
    if (json['turnInProgress'] != true) return session;
    return session.copyWith(
      history: session.finishInterruptedTurn(
        SystemMessage(
          id: '${session.id}-interrupted-${session.history.length}',
          timestamp: session.lastActive,
          text:
              'Deckcode closed before this turn finished. Check the workspace before retrying.',
          type: StatusType.warning,
          endsTurnEarly: true,
        ),
      ),
    );
  }
}

/// Older plays were labelled with how many house rules rode along
/// ("Patch Bug  ·  1 Joker"); that count is noise in titles and bubbles.
/// "Patch Bug  ·  with Git Diff": the context cards are detail, not title.
final _contextSuffix = RegExp(r'\s+·\s+with .*$');

String stripRuleCount(String text) =>
    text.replaceAll(RegExp(r'\s+·\s+\d+ Jokers?(?=\n|$)'), '');
