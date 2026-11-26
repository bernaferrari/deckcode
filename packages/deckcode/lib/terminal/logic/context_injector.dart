import 'dart:io';

/// Handles context injection for @mentions in prompts.
/// Extracts context logic from TerminalProvider for better testability.
class ContextInjector {
  /// Sensitive file patterns that should not be injected
  static const sensitivePatterns = [
    '.env',
    'id_rsa',
    '.pem',
    'credentials',
    'secrets',
  ];

  /// Process @file mentions and return injected context
  static Future<String> injectFileContext(
    String input,
    String workingDirectory,
  ) async {
    final contextBuffer = StringBuffer();
    final mentions = RegExp(r'@([\w\-.\\/]+)').allMatches(input);

    for (final match in mentions) {
      final path = match.group(1);
      if (path == null) continue;

      try {
        var fullPath = _resolvePath(path, workingDirectory);

        // Skip sensitive files
        if (_isSensitive(fullPath)) {
          contextBuffer.writeln(
            '\n<file path="$path">[Skipped: potentially sensitive file]</file>',
          );
          continue;
        }

        final file = File(fullPath);
        if (await file.exists()) {
          final length = await file.length();
          if (length < 100 * 1024) {
            final content = await file.readAsString();
            contextBuffer.writeln('\n<file path="$path">\n$content\n</file>');
          } else {
            contextBuffer.writeln(
              '\n<file path="$path">[File too large: $length bytes]</file>',
            );
          }
        }
      } catch (e) {
        // Skip files that fail to read
      }
    }

    return contextBuffer.toString();
  }

  /// Process @folder:path mentions
  static Future<String> injectFolderContext(
    String input,
    String workingDirectory,
  ) async {
    final contextBuffer = StringBuffer();
    final folderMentions = RegExp(r'@folder:([^\s]+)').allMatches(input);

    for (final match in folderMentions) {
      final folderPath = match.group(1);
      if (folderPath == null) continue;

      try {
        var fullPath = _resolvePath(folderPath, workingDirectory);
        final dir = Directory(fullPath);

        if (await dir.exists()) {
          int fileCount = 0;
          int totalSize = 0;
          const maxFiles = 20;
          const maxTotalSize = 50 * 1024;

          contextBuffer.writeln('\n<folder path="$folderPath">');

          await for (final entity in dir.list(
            recursive: true,
            followLinks: false,
          )) {
            if (entity is File) {
              if (fileCount >= maxFiles || totalSize >= maxTotalSize) {
                contextBuffer.writeln(
                  '<!-- Truncated: too many files or size limit reached -->',
                );
                break;
              }

              final relativePath = entity.path.replaceFirst('$fullPath/', '');

              // Skip binary files
              if (_isBinaryFile(relativePath)) continue;

              try {
                final length = await entity.length();
                if (length < 10 * 1024 && totalSize + length < maxTotalSize) {
                  final content = await entity.readAsString();
                  contextBuffer.writeln(
                    '<file path="$relativePath">\n$content\n</file>',
                  );
                  fileCount++;
                  totalSize += length;
                }
              } catch (_) {
                // Skip files that fail to read
              }
            }
          }
          contextBuffer.writeln('</folder>');
        }
      } catch (e) {
        // Skip folders that fail
      }
    }

    return contextBuffer.toString();
  }

  /// Process @git mentions
  static Future<String> injectGitContext(
    String input,
    String workingDirectory,
  ) async {
    final contextBuffer = StringBuffer();
    final gitMentions = RegExp(r'@git(?::(\w+))?').allMatches(input);

    for (final match in gitMentions) {
      final variant = match.group(1) ?? 'diff';

      try {
        String gitCommand;
        switch (variant) {
          case 'staged':
            gitCommand = 'git diff --staged';
            break;
          case 'status':
            gitCommand = 'git status --short';
            break;
          case 'log':
            gitCommand = 'git log --oneline -10';
            break;
          default:
            gitCommand = 'git diff';
        }

        final result = await Process.run('sh', [
          '-c',
          gitCommand,
        ], workingDirectory: workingDirectory);

        final output = result.stdout.toString().trim();
        if (output.isNotEmpty) {
          contextBuffer.writeln(
            '\n<git command="$gitCommand">\n$output\n</git>',
          );
        } else {
          contextBuffer.writeln(
            '\n<git command="$gitCommand">[No changes]</git>',
          );
        }
      } catch (e) {
        // Skip git context on error
      }
    }

    return contextBuffer.toString();
  }

  /// Inject all context types
  static Future<String> injectAll(String input, String workingDirectory) async {
    final buffer = StringBuffer();

    buffer.write(await injectFileContext(input, workingDirectory));
    buffer.write(await injectFolderContext(input, workingDirectory));
    buffer.write(await injectGitContext(input, workingDirectory));

    return buffer.toString();
  }

  static String _resolvePath(String path, String workingDirectory) {
    if (path.startsWith('/')) return path;
    return workingDirectory.endsWith('/')
        ? '$workingDirectory$path'
        : '$workingDirectory/$path';
  }

  static bool _isSensitive(String path) {
    final lowerPath = path.toLowerCase();
    return sensitivePatterns.any((p) => lowerPath.contains(p));
  }

  static bool _isBinaryFile(String path) {
    return path.endsWith('.png') ||
        path.endsWith('.jpg') ||
        path.endsWith('.ico') ||
        path.endsWith('.ttf') ||
        path.contains('.git/');
  }
}
