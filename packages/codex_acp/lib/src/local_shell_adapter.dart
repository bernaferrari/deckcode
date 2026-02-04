import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'acp_agent_client.dart';
import 'package:uuid/uuid.dart';

/// Adapter for running local shell commands
class LocalShellAdapter implements AcpAgentClient {
  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  String? _sessionId;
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
          _emitError('cd: no such file or directory: $target');
          return {'stopReason': 'end_turn'};
        }
      } catch (e) {
        _emitError('cd error: $e');
        return {'stopReason': 'end_turn'};
      }
    }

    // 2. Execute process
    try {
      // Split command and args roughly (not robust for quotes, but fine for simple_cmd)
      final parts = trimmed.split(' ');
      if (parts.isEmpty) return {'stopReason': 'end_turn'};

      final cmd = parts.first;
      final args = parts.skip(1).toList();

      final process = await Process.start(
        cmd,
        args,
        workingDirectory: _currentCwd,
        runInShell: true, // Use shell to resolve PATH and globs
      );

      // Stream stdout
      process.stdout.transform(utf8.decoder).listen((data) {
        _emitText(data);
      });

      // Stream stderr
      process.stderr.transform(utf8.decoder).listen((data) {
        _emitError(data, isFatal: false);
      });

      final exitCode = await process.exitCode;

      // Optional: Emit exit code info if non-zero
      if (exitCode != 0) {
        // _emitError('Exited with code $exitCode', isFatal: false);
      }

      return {'stopReason': 'end_turn'};
    } catch (e) {
      _emitError('Failed to execute: $e');
      return {'stopReason': 'error', 'error': e.toString()};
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

  void _emitError(String text, {bool isFatal = true}) {
    // Sending as text or status? Stderr is usually text in terminal.
    // But for "error", let's make it visible.
    // If it's a fatal error, stopReason handles it.
    // If it's just stderr output, stream it as text but maybe red?
    // For now, stream as normal text to look like terminal.
    _emitText(text);
  }

  @override
  Future<void> cancel() async {
    // No-op for now
  }

  @override
  Future<void> close() async {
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
