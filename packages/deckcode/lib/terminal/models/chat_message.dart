enum StatusType { info, success, warning, error }

/// Status of a tool call execution
enum ToolCallStatus {
  running,
  completed,
  failed;

  String toJson() => name;

  /// Also accepts ACP statuses: `pending`, `in_progress`, `completed`,
  /// `failed`.
  static ToolCallStatus fromJson(dynamic json) => switch (json) {
    'completed' => ToolCallStatus.completed,
    'failed' => ToolCallStatus.failed,
    _ => ToolCallStatus.running,
  };
}

sealed class ChatMessage {
  final String id;
  final DateTime timestamp;

  const ChatMessage({required this.id, required this.timestamp});

  Map<String, dynamic> toJson();

  static ChatMessage fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String;
    switch (type) {
      case 'user':
        return UserMessage.fromJson(json);
      case 'agent':
        return AgentMessage.fromJson(json);
      case 'tool':
        return ToolCallMessage.fromJson(json);
      case 'system':
        return SystemMessage.fromJson(json);
      case 'plan':
        return PlanMessage.fromJson(json);
      case 'permission':
        return PermissionMessage.fromJson(json);
      case 'thought':
        return ThoughtMessage.fromJson(json);
      default:
        throw FormatException('Unknown ChatMessage type: $type');
    }
  }
}

class PlanMessage extends ChatMessage {
  final List<String> items;

  const PlanMessage({
    required super.id,
    required super.timestamp,
    required this.items,
  });

  @override
  Map<String, dynamic> toJson() => {
    'type': 'plan',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'items': items,
  };

  factory PlanMessage.fromJson(Map<String, dynamic> json) {
    return PlanMessage(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      items: (json['items'] as List).cast<String>(),
    );
  }

  PlanMessage copyWith({List<String>? items}) {
    return PlanMessage(
      id: id,
      timestamp: timestamp,
      items: items ?? this.items,
    );
  }
}

/// The workflow step a prompt was sent for, kept so its result can name it.
class PlayedHand {
  final String name;

  final String? card;
  final bool demo;

  /// The step was meant to run a test or analyzer.
  final bool check;
  const PlayedHand({
    required this.name,
    this.card,
    this.demo = false,
    this.check = false,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    if (card != null) 'card': card,
    if (demo) 'demo': true,
    if (check) 'check': true,
  };

  static PlayedHand? fromJson(Object? json) {
    if (json is! Map) return null;
    return PlayedHand(
      name: json['name']?.toString() ?? '',
      card: json['card'] as String?,
      demo: json['demo'] == true,
      check: json['check'] == true,
    );
  }
}

class UserMessage extends ChatMessage {
  final String text;
  final List<String> imagePaths;
  final PlayedHand? hand;
  final int activeRules;
  final bool simulated;

  const UserMessage({
    required super.id,
    required super.timestamp,
    required this.text,
    this.imagePaths = const [],
    this.hand,
    this.activeRules = 0,
    this.simulated = false,
  });

  @override
  Map<String, dynamic> toJson() => {
    'type': 'user',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'text': text,
    'imagePaths': imagePaths,
    if (simulated) 'simulated': true,
    if (hand != null) 'hand': hand!.toJson(),
    if (activeRules > 0) 'activeRules': activeRules,
  };

  factory UserMessage.fromJson(Map<String, dynamic> json) {
    return UserMessage(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      text: json['text'] as String,
      imagePaths:
          (json['imagePaths'] as List<dynamic>?)?.cast<String>() ?? const [],
      simulated:
          json['simulated'] == true ||
          PlayedHand.fromJson(json['hand'])?.demo == true,
      hand: PlayedHand.fromJson(json['hand']),
      activeRules: json['activeRules'] as int? ?? 0,
    );
  }

  UserMessage copyWith({String? text, List<String>? imagePaths}) {
    return UserMessage(
      id: id,
      timestamp: timestamp,
      text: text ?? this.text,
      imagePaths: imagePaths ?? this.imagePaths,
      hand: hand,
      simulated: simulated,
      activeRules: activeRules,
    );
  }
}

class AgentMessage extends ChatMessage {
  final String text;
  final String agentName;
  final bool isThinking;
  final Duration? thinkingDuration;

  const AgentMessage({
    required super.id,
    required super.timestamp,
    required this.text,
    required this.agentName,
    this.isThinking = false,
    this.thinkingDuration,
  });

  @override
  Map<String, dynamic> toJson() => {
    'type': 'agent',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'text': text,
    'agentName': agentName,
    'isThinking': isThinking,
    'thinkingDurationMicroseconds': thinkingDuration?.inMicroseconds,
  };

  factory AgentMessage.fromJson(Map<String, dynamic> json) {
    return AgentMessage(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      text: json['text'] as String,
      agentName: json['agentName'] as String,
      isThinking: json['isThinking'] as bool? ?? false,
      thinkingDuration: json['thinkingDurationMicroseconds'] != null
          ? Duration(microseconds: json['thinkingDurationMicroseconds'] as int)
          : null,
    );
  }

  AgentMessage copyWith({
    String? text,
    String? agentName,
    bool? isThinking,
    Duration? thinkingDuration,
  }) {
    return AgentMessage(
      id: id,
      timestamp: timestamp,
      text: text ?? this.text,
      agentName: agentName ?? this.agentName,
      isThinking: isThinking ?? this.isThinking,
      thinkingDuration: thinkingDuration ?? this.thinkingDuration,
    );
  }
}

/// The agent's reasoning, streamed as it thinks.
class ThoughtMessage extends ChatMessage {
  final String text;

  /// When the last chunk arrived.
  final DateTime updatedAt;

  const ThoughtMessage({
    required super.id,
    required super.timestamp,
    required this.text,
    required this.updatedAt,
  });

  Duration get duration => updatedAt.difference(timestamp);

  ThoughtMessage append(String chunk, DateTime at) => ThoughtMessage(
    id: id,
    timestamp: timestamp,
    text: text + chunk,
    updatedAt: at,
  );

  @override
  Map<String, dynamic> toJson() => {
    'type': 'thought',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'text': text,
  };

  factory ThoughtMessage.fromJson(Map<String, dynamic> json) {
    final timestamp = DateTime.parse(json['timestamp'] as String);
    return ThoughtMessage(
      id: json['id'] as String,
      timestamp: timestamp,
      text: json['text'] as String? ?? '',
      updatedAt: DateTime.tryParse('${json['updatedAt']}') ?? timestamp,
    );
  }
}

class ToolCallMessage extends ChatMessage {
  final String toolName;
  final String callId;
  final String? kind;
  final String? command;
  String get commandOrTitle => command ?? toolName;
  final ToolCallStatus status;
  final String? output;

  const ToolCallMessage({
    required super.id,
    required super.timestamp,
    required this.toolName,
    required this.callId,
    this.kind,
    this.command,
    required this.status,
    this.output,
  });

  @override
  Map<String, dynamic> toJson() => {
    'type': 'tool',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'toolName': toolName,
    'callId': callId,
    if (kind != null) 'kind': kind,
    if (command != null) 'command': command,
    'status': status.toJson(),
    'output': output,
  };

  factory ToolCallMessage.fromJson(Map<String, dynamic> json) {
    return ToolCallMessage(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      toolName: json['toolName'] as String,
      callId: json['callId'] as String,
      kind: json['kind'] as String?,
      command: json['command'] as String?,
      status: ToolCallStatus.fromJson(json['status']),
      output: json['output'] as String?,
    );
  }

  ToolCallMessage copyWith({
    String? toolName,
    String? kind,
    String? command,
    ToolCallStatus? status,
    String? output,
  }) {
    return ToolCallMessage(
      id: id,
      timestamp: timestamp,
      toolName: toolName ?? this.toolName,
      callId: callId,
      kind: kind ?? this.kind,
      command: command ?? this.command,
      status: status ?? this.status,
      output: output ?? this.output,
    );
  }
}

/// One choice the agent offers when it asks for permission.
class PermissionOption {
  final String id;
  final String name;

  /// `allow_once`, `allow_always`, `reject_once` or `reject_always`.
  final String kind;

  const PermissionOption({
    required this.id,
    required this.name,
    required this.kind,
  });

  bool get allows => kind.startsWith('allow');

  /// Keyboard shortcut shown on the slip.
  String? get shortcut => switch (kind) {
    'allow_once' => 'Y',
    'allow_always' => 'A',
    'reject_once' => 'N',
    _ => null,
  };

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'kind': kind};

  factory PermissionOption.fromJson(Map<String, dynamic> json) =>
      PermissionOption(
        id: json['id'] as String,
        name: json['name'] as String,
        kind: json['kind'] as String? ?? '',
      );
}

/// The agent is waiting for the user to approve a tool call.
class PermissionMessage extends ChatMessage {
  final String title;
  final String? detail;
  final List<PermissionOption> options;

  /// The option the user picked; `null` with [isResolved] means dismissed.
  final String? selectedOptionId;
  final bool isResolved;

  const PermissionMessage({
    required super.id,
    required super.timestamp,
    required this.title,
    required this.options,
    this.detail,
    this.selectedOptionId,
    this.isResolved = false,
  });

  bool get isPending => !isResolved;

  PermissionOption? get selected =>
      options.where((o) => o.id == selectedOptionId).firstOrNull;

  PermissionMessage resolve(String? optionId) => PermissionMessage(
    id: id,
    timestamp: timestamp,
    title: title,
    detail: detail,
    options: options,
    selectedOptionId: optionId,
    isResolved: true,
  );

  @override
  Map<String, dynamic> toJson() => {
    'type': 'permission',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'title': title,
    'detail': detail,
    'options': options.map((o) => o.toJson()).toList(),
    'selectedOptionId': selectedOptionId,
    'isResolved': isResolved,
  };

  factory PermissionMessage.fromJson(Map<String, dynamic> json) =>
      PermissionMessage(
        id: json['id'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        title: json['title'] as String? ?? 'Tool call',
        detail: json['detail'] as String?,
        options: [
          for (final o in (json['options'] as List?) ?? const [])
            PermissionOption.fromJson((o as Map).cast<String, dynamic>()),
        ],
        selectedOptionId: json['selectedOptionId'] as String?,
        isResolved: json['isResolved'] as bool? ?? true,
      );
}

class SystemMessage extends ChatMessage {
  final String text;
  final StatusType type;
  final bool endsTurnEarly;

  const SystemMessage({
    required super.id,
    required super.timestamp,
    required this.text,
    this.type = StatusType.info,
    this.endsTurnEarly = false,
  });

  @override
  Map<String, dynamic> toJson() => {
    'type': 'system',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'text': text,
    'statusType': type.index,
    if (endsTurnEarly) 'endsTurnEarly': true,
  };

  factory SystemMessage.fromJson(Map<String, dynamic> json) {
    return SystemMessage(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      text: json['text'] as String,
      type: StatusType.values[json['statusType'] as int],
      endsTurnEarly: json['endsTurnEarly'] == true,
    );
  }

  SystemMessage copyWith({String? text, StatusType? type}) {
    return SystemMessage(
      id: id,
      timestamp: timestamp,
      text: text ?? this.text,
      type: type ?? this.type,
      endsTurnEarly: endsTurnEarly,
    );
  }
}
