enum ConnectionState { disconnected, connecting, connected, error }

class Session {
  final String id;
  final String name;
  final ConnectionState connectionState;
  final List<String> history;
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
    List<String>? history,
    String? activeAgentName,
    String? statusMessage,
  }) {
    return Session(
      id: id,
      name: name ?? this.name,
      connectionState: connectionState ?? this.connectionState,
      history: history ?? this.history,
      activeAgentName: activeAgentName ?? this.activeAgentName,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}
