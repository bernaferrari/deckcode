import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Transport abstraction for agent communication
abstract class AgentTransport {
  Future<void> initialize();
  Stream<Map<String, dynamic>> onMessage();
  Future<void> send(Map<String, dynamic> message);
  Future<void> close();
}

/// MCP Transport (Model Context Protocol)
///
/// Uses Content-Length headers like LSP:
/// - `Content-Length: <bytes>\r\n\r\n<JSON>`
///
/// Used by: Codex, Claude Code
/// See: https://modelcontextprotocol.io
class McpTransport implements AgentTransport {
  final String command;
  final List<String> args;
  Process? _process;
  final _controller = StreamController<Map<String, dynamic>>.broadcast();

  final List<int> _buffer = [];
  int? _expectedLength;

  McpTransport(this.command, [this.args = const []]);

  @override
  Future<void> initialize() async {
    _process = await Process.start(
      command,
      args,
      workingDirectory: Directory.current.path,
    );

    _process!.stdout.listen(_onData);
    _process!.stderr.transform(utf8.decoder).listen((data) {
      print('Agent Stderr: $data');
    });
  }

  void _onData(List<int> data) {
    _buffer.addAll(data);
    _processBuffer();
  }

  void _processBuffer() {
    while (true) {
      if (_expectedLength == null) {
        // Look for \r\n\r\n (header end)
        final headerEnd = _findHeaderEnd(_buffer);
        if (headerEnd == -1) return;

        final headerBytes = _buffer.sublist(0, headerEnd);
        final headerString = utf8.decode(headerBytes);
        final headers = _parseHeaders(headerString);

        if (headers.containsKey('Content-Length')) {
          _expectedLength = int.parse(headers['Content-Length']!);
        } else {
          // No Content-Length, skip this chunk
          _buffer.removeRange(0, headerEnd + 4);
          continue;
        }

        _buffer.removeRange(0, headerEnd + 4); // +4 for \r\n\r\n
      }

      if (_expectedLength != null) {
        if (_buffer.length >= _expectedLength!) {
          final messageBytes = _buffer.sublist(0, _expectedLength!);
          final messageString = utf8.decode(messageBytes);
          try {
            final json = jsonDecode(messageString) as Map<String, dynamic>;
            _controller.add(json);
          } catch (e) {
            print('JSON Parse Error: $e');
          }

          _buffer.removeRange(0, _expectedLength!);
          _expectedLength = null;
        } else {
          return; // Wait for more data
        }
      }
    }
  }

  int _findHeaderEnd(List<int> bytes) {
    for (int i = 0; i < bytes.length - 3; i++) {
      if (bytes[i] == 13 &&
          bytes[i + 1] == 10 &&
          bytes[i + 2] == 13 &&
          bytes[i + 3] == 10) {
        return i;
      }
    }
    return -1;
  }

  Map<String, String> _parseHeaders(String headerString) {
    final headers = <String, String>{};
    final lines = headerString.split('\r\n');
    for (final line in lines) {
      final colonIndex = line.indexOf(': ');
      if (colonIndex != -1) {
        headers[line.substring(0, colonIndex)] = line.substring(colonIndex + 2);
      }
    }
    return headers;
  }

  @override
  Stream<Map<String, dynamic>> onMessage() => _controller.stream;

  @override
  Future<void> send(Map<String, dynamic> message) async {
    if (_process == null) await initialize();

    final jsonStr = jsonEncode(message);
    final utf8Bytes = utf8.encode(jsonStr);
    final header = 'Content-Length: ${utf8Bytes.length}\r\n\r\n';

    _process!.stdin.write(header);
    _process!.stdin.add(utf8Bytes);
    await _process!.stdin.flush();
  }

  @override
  Future<void> close() async {
    await _process?.stdin.close();
    _process?.kill();
    await _controller.close();
  }
}

/// ACP Transport (Agent Client Protocol)
///
/// Uses newline-delimited JSON (NDJSON):
/// - Each message is a JSON object followed by \n
/// - Messages MUST NOT contain embedded newlines
///
/// Used by: Gemini (--experimental-acp)
/// See: https://agentclientprotocol.com/protocol/transports
class AcpTransport implements AgentTransport {
  final String command;
  final List<String> args;
  Process? _process;
  final _controller = StreamController<Map<String, dynamic>>.broadcast();
  String _buffer = '';

  AcpTransport(this.command, [this.args = const []]);

  @override
  Future<void> initialize() async {
    _process = await Process.start(
      command,
      args,
      workingDirectory: Directory.current.path,
    );

    _process!.stdout.transform(utf8.decoder).listen(_onData);
    _process!.stderr.transform(utf8.decoder).listen((data) {
      print('Agent Stderr: $data');
    });
  }

  void _onData(String data) {
    _buffer += data;
    _processBuffer();
  }

  void _processBuffer() {
    while (true) {
      final newlineIndex = _buffer.indexOf('\n');
      if (newlineIndex == -1) return;

      final line = _buffer.substring(0, newlineIndex).trim();
      _buffer = _buffer.substring(newlineIndex + 1);

      if (line.isEmpty) continue;

      try {
        final json = jsonDecode(line) as Map<String, dynamic>;
        _controller.add(json);
      } catch (e) {
        print('JSON Parse Error: $e');
      }
    }
  }

  @override
  Stream<Map<String, dynamic>> onMessage() => _controller.stream;

  @override
  Future<void> send(Map<String, dynamic> message) async {
    if (_process == null) await initialize();

    final jsonStr = jsonEncode(message);
    _process!.stdin.writeln(jsonStr);
    await _process!.stdin.flush();
  }

  @override
  Future<void> close() async {
    await _process?.stdin.close();
    _process?.kill();
    await _controller.close();
  }
}
