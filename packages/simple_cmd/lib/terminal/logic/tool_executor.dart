import 'dart:io';

class ToolExecutor {
  /// Executes a tool call and returns the output string.
  static Future<String> execute(
    String toolName,
    Map<String, dynamic> args, {
    required String workingDirectory,
  }) async {
    try {
      switch (toolName) {
        case 'edit_file':
        case 'write_file': // Common alias
          return await _editFile(args, workingDirectory);
        case 'read_file':
          return await _readFile(args, workingDirectory);
        case 'list_files':
        case 'ls':
          return await _listFiles(args, workingDirectory);
        case 'run_command':
        case 'bash':
          return await _runCommand(args, workingDirectory);
        default:
          return 'Error: Unknown tool "$toolName"';
      }
    } catch (e) {
      return 'Error executing $toolName: $e';
    }
  }

  static Future<String> _editFile(
    Map<String, dynamic> args,
    String workDir,
  ) async {
    final path = args['path'] as String?;
    final content = args['content'] as String?;

    if (path == null || content == null) {
      return 'Error: edit_file requires "path" and "content" arguments.';
    }

    final file = File(_resolvePath(workDir, path));
    await file.parent.create(recursive: true);
    await file.writeAsString(content);

    return 'Successfully wrote to $path';
  }

  static Future<String> _readFile(
    Map<String, dynamic> args,
    String workDir,
  ) async {
    final path = args['path'] as String?;
    if (path == null) return 'Error: read_file requires "path" argument.';

    final file = File(_resolvePath(workDir, path));
    if (!await file.exists()) {
      return 'Error: File not found at $path';
    }

    return await file.readAsString();
  }

  static Future<String> _listFiles(
    Map<String, dynamic> args,
    String workDir,
  ) async {
    final path = args['path'] as String? ?? '.';
    final dir = Directory(_resolvePath(workDir, path));

    if (!await dir.exists()) {
      return 'Error: Directory not found at $path';
    }

    final entities = await dir.list().toList();
    final names = entities.map((e) {
      final name = e.path.split('/').last;
      return e is Directory ? '$name/' : name;
    }).toList();

    // Sort directories first
    names.sort((a, b) {
      final aIsDir = a.endsWith('/');
      final bIsDir = b.endsWith('/');
      if (aIsDir != bIsDir) return aIsDir ? -1 : 1;
      return a.compareTo(b);
    });

    return names.join('\n');
  }

  static Future<String> _runCommand(
    Map<String, dynamic> args,
    String workDir,
  ) async {
    final command = args['command'] as String?;
    if (command == null) return 'Error: run_command requires "command".';

    // parse command with quotes handling
    final parts = _splitCommand(command);
    if (parts.isEmpty) return '';

    final cmd = parts.first;
    final cmdArgs = parts.skip(1).toList();

    final result = await Process.run(
      cmd,
      cmdArgs,
      workingDirectory: workDir,
      runInShell: true,
    );

    final stdout = result.stdout.toString().trim();
    final stderr = result.stderr.toString().trim();
    final exitCode = result.exitCode;

    if (exitCode != 0) {
      return 'Exit code: $exitCode\n$stderr\n$stdout';
    }

    return stdout;
  }

  static String _resolvePath(String workDir, String path) {
    if (path.startsWith('/')) return path;
    if (path.startsWith('~/')) {
      final home = Platform.environment['HOME'] ?? '/';
      return path.replaceFirst('~/', '$home/');
    }
    return workDir.endsWith('/') ? '$workDir$path' : '$workDir/$path';
  }

  static List<String> _splitCommand(String command) {
    final result = <String>[];
    final regex = RegExp(r'''([^\s"']+)|"([^"]*)"|'([^']*)' ''');
    for (final match in regex.allMatches(command)) {
      result.add(match.group(1) ?? match.group(2) ?? match.group(3) ?? '');
    }
    return result.where((s) => s.isNotEmpty).toList();
  }
}
