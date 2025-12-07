import 'dart:io';
import 'package:dev_cleaner/services/tools/tool_registry.dart';

class ListDirectoryTool extends AgentTool {
  @override
  String get name => "list_directory";

  @override
  String get description =>
      "List files and directories in a given path. Use this to explore the codebase.";

  @override
  Map<String, dynamic> get parametersSchema => {
    "type": "object",
    "properties": {
      "path": {
        "type": "string",
        "description": "The absolute path to the directory to list.",
      },
    },
    "required": ["path"],
  };

  @override
  Future<String> execute(Map<String, dynamic> arguments) async {
    final path = arguments['path'] as String;
    try {
      final dir = Directory(path);
      if (!await dir.exists()) {
        return "Error: Directory '$path' does not exist.";
      }
      final List<FileSystemEntity> entities = await dir.list().toList();
      final StringBuffer buffer = StringBuffer();
      buffer.writeln("Contents of $path:");
      for (final entity in entities) {
        final stat = await entity.stat();
        final type = stat.type == FileSystemEntityType.directory
            ? "[DIR]"
            : "[FILE]";
        buffer.writeln("$type ${entity.path.split('/').last}");
      }
      return buffer.toString();
    } catch (e) {
      return "Error listing directory: $e";
    }
  }
}

class ReadFileTool extends AgentTool {
  @override
  String get name => "read_file";

  @override
  String get description =>
      "Read the contents of a file. Use this to read code or configuration files.";

  @override
  Map<String, dynamic> get parametersSchema => {
    "type": "object",
    "properties": {
      "path": {
        "type": "string",
        "description": "The absolute path to the file to read.",
      },
    },
    "required": ["path"],
  };

  @override
  Future<String> execute(Map<String, dynamic> arguments) async {
    final path = arguments['path'] as String;
    try {
      final file = File(path);
      if (!await file.exists()) {
        return "Error: File '$path' does not exist.";
      }
      // Read as string, limit size ideally, but for now full read
      final content = await file.readAsString();
      return content;
    } catch (e) {
      return "Error reading file: $e";
    }
  }
}

class WriteFileTool extends AgentTool {
  @override
  String get name => "write_file";

  @override
  String get description =>
      "Write content to a file. Overwrites existing content. Use this to create or update files.";

  @override
  Map<String, dynamic> get parametersSchema => {
    "type": "object",
    "properties": {
      "path": {
        "type": "string",
        "description": "The absolute path to the file to write.",
      },
      "content": {"type": "string", "description": "The content to write."},
    },
    "required": ["path", "content"],
  };

  @override
  Future<String> execute(Map<String, dynamic> arguments) async {
    final path = arguments['path'] as String;
    final content = arguments['content'] as String;
    try {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsString(content);
      return "Successfully wrote to '$path'.";
    } catch (e) {
      return "Error writing file: $e";
    }
  }
}

class RunCommandTool extends AgentTool {
  @override
  String get name => "run_command";

  @override
  String get description =>
      "Run a shell command on the user's system (macOS). CAUTION: Only run safe commands.";

  @override
  Map<String, dynamic> get parametersSchema => {
    "type": "object",
    "properties": {
      "command": {"type": "string", "description": "The command to run."},
    },
    "required": ["command"],
  };

  @override
  Future<String> execute(Map<String, dynamic> arguments) async {
    final command = arguments['command'] as String;
    try {
      // Using sh -c to allow complex commands
      final process = await Process.run('sh', ['-c', command]);
      final stdout = process.stdout.toString();
      final stderr = process.stderr.toString();
      if (stderr.isNotEmpty) {
        return "Exit Code: ${process.exitCode}\nSTDOUT:\n$stdout\nSTDERR:\n$stderr";
      }
      return "Exit Code: ${process.exitCode}\nSTDOUT:\n$stdout";
    } catch (e) {
      return "Error running command: $e";
    }
    // ... (RunCommandTool end)
  }
}

class GrepTool extends AgentTool {
  @override
  String get name => "grep";

  @override
  String get description =>
      "Search for a pattern in a file or directory (recursive). Returns file paths and matching lines.";

  @override
  Map<String, dynamic> get parametersSchema => {
    "type": "object",
    "properties": {
      "path": {
        "type": "string",
        "description": "Directory or file to search in.",
      },
      "pattern": {
        "type": "string",
        "description": "Regex pattern or string to search for.",
      },
    },
    "required": ["path", "pattern"],
  };

  @override
  Future<String> execute(Map<String, dynamic> arguments) async {
    final path = arguments['path'] as String;
    final pattern = arguments['pattern'] as String;

    // Basic Dart implementation (could use `grep` command if available, but this is cross-platformish)
    // For safety/simplicity, let's use `grep` command since we are on Mac and it's robust.
    // But wait, using `grep` command might be blocked by SafetyGuard if we were wrapping it in `run_command`.
    // Since this is a dedicated tool, we can allow it or restrict it.
    // Let's implement in Dart to be safe/standalone.

    try {
      final dir = Directory(path);
      final file = File(path);

      if (await file.exists()) {
        return _grepFile(file, pattern);
      } else if (await dir.exists()) {
        final buffer = StringBuffer();
        await for (final entity in dir.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is File) {
            final result = await _grepFile(entity, pattern);
            if (result.isNotEmpty) buffer.write(result);
          }
        }
        return buffer.toString().isEmpty
            ? "No matches found."
            : buffer.toString();
      } else {
        return "Path not found.";
      }
    } catch (e) {
      return "Error searching: $e";
    }
  }

  Future<String> _grepFile(File file, String pattern) async {
    try {
      // Avoid binary files
      if (file.path.endsWith('.png') ||
          file.path.endsWith('.jpg') ||
          file.path.endsWith('.ds_store'))
        return "";

      final lines = await file.readAsLines();
      final buffer = StringBuffer();
      final regex = RegExp(pattern);

      for (int i = 0; i < lines.length; i++) {
        if (regex.hasMatch(lines[i])) {
          buffer.writeln("${file.path}:${i + 1}: ${lines[i].trim()}");
        }
      }
      return buffer.toString();
    } catch (e) {
      return ""; // Ignore read errors
    }
  }
}

class ReplaceInFileTool extends AgentTool {
  @override
  String get name => "replace_in_file";

  @override
  String get description =>
      "Replace a string or regex pattern in a file. Use this for targeted edits.";

  @override
  Map<String, dynamic> get parametersSchema => {
    "type": "object",
    "properties": {
      "path": {"type": "string"},
      "search": {"type": "string", "description": "String to find"},
      "replace": {"type": "string", "description": "String to replace with"},
    },
    "required": ["path", "search", "replace"],
  };

  @override
  Future<String> execute(Map<String, dynamic> arguments) async {
    final path = arguments['path'] as String;
    final search = arguments['search'] as String;
    final replace = arguments['replace'] as String;

    try {
      final file = File(path);
      if (!await file.exists()) return "File not found.";

      final content = await file.readAsString();
      if (!content.contains(search)) return "Search string not found in file.";

      final newContent = content.replaceAll(search, replace);
      await file.writeAsString(newContent);
      return "Successfully replaced content in $path";
    } catch (e) {
      return "Error replacing: $e";
    }
  }
}
