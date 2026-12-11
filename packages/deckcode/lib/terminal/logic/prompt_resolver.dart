import 'dart:io';
import 'dart:isolate';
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
  final gitMentions = RegExp(
    r'(?<![\w@])@git(?::(staged|status|log|diff))?(?![\w:])',
  ).allMatches(promptText).map((m) => m[1] ?? 'diff').toSet();
  for (final variant in gitMentions) {
    try {
      final wd = directory ?? Directory.current.path;
      final args = switch (variant) {
        'staged' => ['diff', '--staged'],
        'status' => ['status', '--short'],
        'log' => ['log', '--oneline', '-10'],
        _ => ['diff'],
      };
      final gitCommand = "git ${args.join(' ')}";
      final result = await Isolate.run(
        () => Process.runSync('git', args, workingDirectory: wd),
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
