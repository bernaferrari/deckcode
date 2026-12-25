import 'dart:io';
import 'prompt_attachments.dart';

/// Resolve the same explicit attachments for previews and live requests.
Future<String> resolvePrompt(String promptText, String? directory) async {
  final contextBuffer = StringBuffer();
  final attachments = await PromptAttachments.resolve(
    PromptAttachments.mentions(promptText),
    directory,
  );
  contextBuffer.write(attachments.context);

  // @git - Add git diff to context
  final gitMentions =
      RegExp(
            r'(?<![\w@])@git(?::(repo))?(?::(staged|status|log|diff))?(?![\w:])',
          )
          .allMatches(PromptAttachments.outsideCode(promptText))
          .map((m) => (m[1] != null, m[2] ?? 'diff'))
          .toSet();
  for (final (repository, variant) in gitMentions) {
    try {
      if (directory == null || directory.isEmpty) {
        contextBuffer.writeln('[Open a project folder to attach Git context.]');
        break;
      }
      // A working directory alone does not restrict Git to that subtree.
      final args = [
        ...switch (variant) {
          'staged' => ['diff', '--staged'],
          'status' => ['status', '--short'],
          'log' => ['log', '--oneline', '-10'],
          _ => ['diff'],
        },
        '--',
        repository ? ':/' : '.',
      ];
      final gitCommand = "git ${args.join(' ')}";
      final result = await Process.run(
        'git',
        args,
        workingDirectory: directory,
      );
      final output = result.stdout.toString().trim();
      if (result.exitCode != 0) {
        contextBuffer.writeln(
          '<git command="$gitCommand">[Unavailable: ${result.stderr.toString().trim()}]</git>',
        );
      } else if (output.isNotEmpty) {
        contextBuffer.writeln('\n<git command="$gitCommand">\n$output\n</git>');
      } else {
        contextBuffer.writeln(
          '\n<git command="$gitCommand">[No changes]</git>',
        );
      }
    } catch (e) {
      print('Failed to inject git context: $e');
    }
  }

  if (contextBuffer.isNotEmpty) {
    promptText = '$promptText\n\nContext:\n$contextBuffer';
  }

  return promptText;
}
