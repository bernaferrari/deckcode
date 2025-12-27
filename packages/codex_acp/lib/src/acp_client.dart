import 'dart:async';
import 'acp_transport.dart';
import 'agent_config.dart';
import 'package:uuid/uuid.dart';

/// Agent Client supporting both MCP and ACP protocols
///
/// - MCP: https://modelcontextprotocol.io
/// - ACP: https://agentclientprotocol.com
class AgentClient {
  final AgentTransport transport;
  final AgentProtocol protocol;
  final _completers = <String, Completer<dynamic>>{};
  final _updateController = StreamController<Map<String, dynamic>>.broadcast();

  String? _sessionId;
  Map<String, dynamic>? _agentInfo;

  AgentClient({required this.transport, required this.protocol});

  /// Stream of session/update notifications from the agent
  Stream<Map<String, dynamic>> get onUpdate => _updateController.stream;

  /// Current session ID
  String? get sessionId => _sessionId;

  /// Agent information from initialize response
  Map<String, dynamic>? get agentInfo => _agentInfo;

  /// Initialize the connection with the agent
  Future<Map<String, dynamic>> initialize() async {
    await transport.initialize();
    transport.onMessage().listen(_handleMessage);

    Map<String, dynamic> result;

    if (protocol == AgentProtocol.mcp) {
      // MCP protocol initialize
      result = await sendRequest('initialize', {
        'protocolVersion': '2024-11-05',
        'capabilities': {},
        'clientInfo': {'name': 'simple_cmd', 'version': '1.0.0'},
      });

      // MCP requires "initialized" notification after handshake
      await sendNotification('notifications/initialized', {});
    } else {
      // ACP protocol initialize
      result = await sendRequest('initialize', {
        'protocolVersion': 1,
        'clientCapabilities': {
          'fs': {'readTextFile': true, 'writeTextFile': true},
          'terminal': true,
        },
        'clientInfo': {
          'name': 'simple_cmd',
          'title': 'Simple CMD',
          'version': '1.0.0',
        },
      });
    }

    _agentInfo = result['agentInfo'] ?? result['serverInfo'];
    return result;
  }

  /// Create a new session with the agent (ACP only)
  Future<String?> createSession({String? cwd}) async {
    if (protocol == AgentProtocol.acp) {
      final result = await sendRequest('session/new', {
        if (cwd != null) 'cwd': cwd,
      });
      _sessionId = result['sessionId'] as String;
      return _sessionId;
    }
    // MCP doesn't have explicit session management
    _sessionId = const Uuid().v4();
    return _sessionId;
  }

  /// Send a prompt to the agent
  Future<Map<String, dynamic>> prompt(
    String text, {
    List<Map<String, dynamic>>? images,
  }) async {
    if (protocol == AgentProtocol.acp) {
      // ACP session/prompt
      final promptList = <Map<String, dynamic>>[
        {'type': 'text', 'text': text},
      ];

      if (images != null) {
        promptList.addAll(images);
      }

      return await sendRequest('session/prompt', {
        'sessionId': _sessionId,
        'prompt': promptList,
      });
    } else {
      // MCP tools/call - run the agent
      // TODO: Support images in MCP run tool if applicable
      return await sendRequest('tools/call', {
        'name': 'run',
        'arguments': {'prompt': text},
      });
    }
  }

  /// Cancel the current operation
  Future<void> cancel() async {
    if (_sessionId == null) return;

    if (protocol == AgentProtocol.acp) {
      await sendNotification('session/cancel', {'sessionId': _sessionId});
    }
  }

  Future<dynamic> sendRequest(String method, [dynamic params]) async {
    final id = const Uuid().v4();
    final completer = Completer<dynamic>();
    _completers[id] = completer;

    final message = {
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      'params': params,
    };

    await transport.send(message);
    return completer.future;
  }

  Future<void> sendNotification(String method, [dynamic params]) async {
    final message = {'jsonrpc': '2.0', 'method': method, 'params': params};
    await transport.send(message);
  }

  void _handleMessage(Map<String, dynamic> message) {
    if (message.containsKey('id') && message['id'] != null) {
      // Response to a request
      final id = message['id'].toString();
      if (_completers.containsKey(id)) {
        if (message.containsKey('error')) {
          _completers[id]!.completeError(message['error']);
        } else {
          _completers[id]!.complete(message['result']);
        }
        _completers.remove(id);
      }
    } else if (message['method'] == 'session/update') {
      // Session update notification from agent (ACP)
      _updateController.add(message['params'] as Map<String, dynamic>);
    } else if (message['method'] != null) {
      // Other notification
      print('Agent Notification: ${message['method']}');
      _updateController.add(message);
    }
  }

  Future<void> close() async {
    await transport.close();
    await _updateController.close();
  }
}
