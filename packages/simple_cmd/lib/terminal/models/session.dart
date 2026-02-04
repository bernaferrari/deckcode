import 'package:equatable/equatable.dart';
import 'package:simple_cmd/terminal/models/chat_message.dart';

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
  final String? statusMessage;
  final DateTime lastActive;
  final String? workingDirectory;

  Session({
    required this.id,
    required this.name,
    this.connectionState = ConnectionState.disconnected,
    this.history = const [],
    this.activeAgentName,
    this.statusMessage,
    DateTime? lastActive,
    this.workingDirectory,
  }) : lastActive = lastActive ?? DateTime.now();

  bool get isConnected => connectionState == ConnectionState.connected;

  @override
  List<Object?> get props => [
    id,
    name,
    connectionState,
    history.length,
    activeAgentName,
    workingDirectory,
  ];

  Session copyWith({
    String? name,
    ConnectionState? connectionState,
    List<ChatMessage>? history,
    String? activeAgentName,
    String? statusMessage,
    bool clearStatus = false,
    DateTime? lastActive,
    String? workingDirectory,
  }) {
    return Session(
      id: id,
      name: name ?? this.name,
      connectionState: connectionState ?? this.connectionState,
      history: history ?? this.history,
      activeAgentName: activeAgentName ?? this.activeAgentName,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      lastActive: lastActive ?? this.lastActive,
      workingDirectory: workingDirectory ?? this.workingDirectory,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'connectionState': connectionState.index,
    'history': history.map((m) => m.toJson()).toList(),
    'activeAgentName': activeAgentName,
    'statusMessage': statusMessage,
    'lastActive': lastActive.toIso8601String(),
    'workingDirectory': workingDirectory,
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
      lastActive: json['lastActive'] != null
          ? DateTime.parse(json['lastActive'] as String)
          : DateTime.now(),
      workingDirectory: json['workingDirectory'] as String?,
    );
  }
}
