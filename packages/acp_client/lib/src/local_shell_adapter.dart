import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'acp_agent_client.dart';
import 'package:uuid/uuid.dart';

/// Adapter for running local shell commands
class LocalShellAdapter implements AcpAgentClient {
  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  String? _sessionId;
  Process? _running;
  int _generation = 0;
  String _initialCwd;
  String _currentCwd;

  LocalShellAdapter()
    : _initialCwd = Directory.current.path,
      _currentCwd = Directory.current.path;

  @override
  Stream<Map<String, dynamic>> get onUpdate => _messageController.stream;

  @override
  String? get sessionId => _sessionId;

  @override
  Future<Map<String, dynamic>> initialize() async {
    _sessionId = const Uuid().v4();
    return {
      'protocolVersion': 1,
      'agentCapabilities': {},
      'agentInfo': {
        'name': 'local',
        'title': 'Local Terminal',
        'version': '1.0.0',
      },
    };
  }

  @override
  Future<String> createSession({String? cwd}) async {
    _initialCwd = cwd ?? Directory.current.path;
    _currentCwd = _initialCwd;
    return _sessionId!;
  }

  @override
  Future<Map<String, dynamic>> prompt(
    String text, {
    List<Map<String, dynamic>>? images,
  }) async {
    // 1. Handle built-in commands (cd)
    final trimmed = text.trim();
    if (trimmed.startsWith('cd ')) {
      final target = trimmed.substring(3).trim();
      try {
        String newPath;
        if (target.startsWith('/')) {
          newPath = target;
        } else if (target == '~') {
          newPath = Platform.environment['HOME'] ?? '/';
        } else {
          // Resolve relative path
          // Normalize is hard without `path` package, but Directory verifies existence
          if (target == '..') {
            // Use URI resolution for better path handling
            final parent = Directory(_currentCwd).parent.path;
            newPath = parent;
          } else {
            // Resolve path relative to current directory
            // This handles ./foo, ../foo, and simple names
            final uri = Uri.directory(_currentCwd);
            final newUri = uri.resolve(target);
            newPath = newUri.toFilePath();
            // Remove trailing slash if present (toFilePath might add it for directories)
            if (newPath.endsWith(Platform.pathSeparator) &&
                newPath.length > 1) {
              newPath = newPath.substring(0, newPath.length - 1);
            }
          }
        }

        final dir = Directory(newPath);
        if (await dir.exists()) {
          _currentCwd = dir.absolute.path;
          // Emit status update for directory change
          _emitStatus('Changed directory to $_currentCwd', isSystem: true);
          // Special update for UI to sync workdir
          _emitWorkdirUpdate(_currentCwd);
          return {'stopReason': 'end_turn'};
        } else {
          return {
            'stopReason': 'error',
            'error': 'cd: no such directory: $target',
          };
        }
      } catch (e) {
        return {'stopReason': 'error', 'error': 'cd: $e'};
      }
    }

    final turn = ++_generation;
    try {
      final process = await Process.start(
        Platform.isWindows ? 'cmd' : Platform.environment['SHELL'] ?? '/bin/sh',
        Platform.isWindows ? ['/c', text] : ['-lc', text],
        workingDirectory: _currentCwd,
      );
      if (turn != _generation) {
        process.kill();
        return {'stopReason': 'cancelled'};
      }
      _running = process;
      void output(String chunk) {
        if (turn == _generation) _emitText(chunk);
      }

      const decoder = Utf8Decoder(allowMalformed: true);
      final drained = Future.wait([
        process.stdout.transform(decoder).forEach(output),
        process.stderr.transform(decoder).forEach(output),
      ]);
      final exit = await process.exitCode;
      await drained.timeout(
        const Duration(seconds: 2),
        onTimeout: () => <void>[],
      );
      if (turn != _generation) return {'stopReason': 'cancelled'};
      return exit == 0
          ? {'stopReason': 'end_turn'}
          : {'stopReason': 'error', 'error': 'Exit code $exit'};
    } catch (error) {
      return {'stopReason': 'error', 'error': error.toString()};
    } finally {
      if (turn == _generation) _running = null;
    }
  }

  void _emitText(String text) {
    _messageController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': text},
        },
      },
    });
  }

  void _emitStatus(String text, {bool isSystem = false}) {
    _messageController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'agent_status',
          'content': {'type': 'text', 'text': text},
        },
      },
    });
  }

  void _emitWorkdirUpdate(String path) {
    // Hack: The parser looks for "workdir: " prefix in agent_status
    _emitStatus('workdir: $path');
  }

  @override
  Future<void> cancel() async {
    _generation++;
    _running?.kill();
    _running = null;
  }

  @override
  Future<void> close() async {
    await cancel();
    await _messageController.close();
  }

  @override
  Future<dynamic> sendRequest(String method, [params]) async {
    throw UnimplementedError();
  }

  @override
  Future<void> sendNotification(String method, [params]) async {
    // No-op
  }
}
