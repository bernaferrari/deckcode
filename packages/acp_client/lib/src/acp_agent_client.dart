abstract class AcpAgentClient {
  Stream<Map<String, dynamic>> get onUpdate;

  String? get sessionId;

  Future<Map<String, dynamic>> initialize();

  Future<String?> createSession({String? cwd});

  Future<Map<String, dynamic>> prompt(
    String text, {
    List<Map<String, dynamic>>? images,
  });

  Future<void> cancel();

  Future<void> close();

  /// Send a generic JSON-RPC request to the agent
  Future<dynamic> sendRequest(String method, [dynamic params]);

  /// Send a generic JSON-RPC notification to the agent
  Future<void> sendNotification(String method, [dynamic params]);
}
