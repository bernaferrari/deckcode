import 'package:simple_cmd/terminal/widgets/status_message.dart'; // For StatusType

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
}

class UserMessage extends ChatMessage {
  final String text;

  const UserMessage({
    required super.id,
    required super.timestamp,
    required this.text,
  });

  @override
  Map<String, dynamic> toJson() => {
    'type': 'user',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'text': text,
  };

  factory UserMessage.fromJson(Map<String, dynamic> json) {
    return UserMessage(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      text: json['text'] as String,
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
      thinkingDuration:
          json['thinkingDurationMicroseconds'] != null
              ? Duration(
                microseconds: json['thinkingDurationMicroseconds'] as int,
              )
              : null,
    );
  }
}

class ToolCallMessage extends ChatMessage {
  final String toolName;
  final String callId;
  final String status; // 'running', 'completed', 'failed'
  final String? output;

  const ToolCallMessage({
    required super.id,
    required super.timestamp,
    required this.toolName,
    required this.callId,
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
    'status': status,
    'output': output,
  };

  factory ToolCallMessage.fromJson(Map<String, dynamic> json) {
    return ToolCallMessage(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      toolName: json['toolName'] as String,
      callId: json['callId'] as String,
      status: json['status'] as String,
      output: json['output'] as String?,
    );
  }

  ToolCallMessage copyWith({String? status, String? output}) {
    return ToolCallMessage(
      id: id,
      timestamp: timestamp,
      toolName: toolName,
      callId: callId,
      status: status ?? this.status,
      output: output ?? this.output,
    );
  }
}

class SystemMessage extends ChatMessage {
  final String text;
  final StatusType type;

  const SystemMessage({
    required super.id,
    required super.timestamp,
    required this.text,
    this.type = StatusType.info,
  });

  @override
  Map<String, dynamic> toJson() => {
    'type': 'system',
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'text': text,
    'statusType': type.index,
  };

  factory SystemMessage.fromJson(Map<String, dynamic> json) {
    return SystemMessage(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      text: json['text'] as String,
      type: StatusType.values[json['statusType'] as int],
    );
  }
}
