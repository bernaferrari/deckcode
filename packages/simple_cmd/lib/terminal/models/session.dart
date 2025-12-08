import 'package:simple_cmd/terminal/models/chat_message.dart';

enum ConnectionState { disconnected, connecting, connected, error }

class Session {
  final String id;
  final String name;
  final ConnectionState connectionState;
  final List<ChatMessage> history;
  final String? activeAgentName;
  final String? statusMessage; // For ephemeral status (e.g. "Starting...")

  const Session({
    required this.id,
    required this.name,
    this.connectionState = ConnectionState.disconnected,
    this.history = const [],
    this.activeAgentName,
    this.statusMessage,
  });

  bool get isConnected => connectionState == ConnectionState.connected;

  Session copyWith({
    String? name,
    ConnectionState? connectionState,
    List<ChatMessage>? history,
    String? activeAgentName,
    String? statusMessage,
    bool clearStatus = false,
  }) {
    return Session(
      id: id,
      name: name ?? this.name,
      connectionState: connectionState ?? this.connectionState,
      history: history ?? this.history,
      activeAgentName: activeAgentName ?? this.activeAgentName,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'connectionState': connectionState.index,
    'history': history.map((m) => m.toJson()).toList(),
    'activeAgentName': activeAgentName,
    'statusMessage': statusMessage,
  };

  factory Session.fromJson(Map<String, dynamic> json) {
    return Session(
      id: json['id'] as String,
      name: json['name'] as String,
      connectionState:
          ConnectionState.values[json['connectionState'] as int? ?? 0],
      history:
          (json['history'] as List?)
              ?.map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      activeAgentName: json['activeAgentName'] as String?,
      statusMessage: json['statusMessage'] as String?,
    );
  }
}
