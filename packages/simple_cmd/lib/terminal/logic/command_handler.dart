import 'dart:io';
import 'package:simple_cmd/terminal/models/chat_message.dart';
import 'package:simple_cmd/terminal/models/session.dart';
import 'package:simple_cmd/terminal/widgets/status_message.dart';
import 'package:simple_cmd/terminal/logic/tool_executor.dart';
import 'package:uuid/uuid.dart';

/// Handles slash command processing for the terminal.
/// Extracts command logic from TerminalProvider for better testability.
class CommandHandler {
  /// Process a slash command and return the result.
  /// Returns null if the command should continue to normal prompt execution.
  static Future<CommandResult?> process(String input, Session session) async {
    if (!input.startsWith('/')) return null;

    final parts = input.split(' ');
    final cmd = parts.first.toLowerCase();
    final argsStr = parts.length > 1 ? input.substring(cmd.length).trim() : '';

    switch (cmd) {
      case '/connect':
        return CommandResult.createSession('Remote ($argsStr)', argsStr);

      case '/new':
        return CommandResult.createSession('New Session', null);

      case '/init':
        final result = await ToolExecutor.execute(
          'write_file',
          {
            'path': 'AGENTS.md',
            'content':
                '# Agent Instructions\n\n'
                'This file contains instructions for AI agents working in this codebase.\n'
                '1. Always run tests after changes.\n'
                '2. Follow the existing project structure.\n'
                '3. Use descriptive commit messages.\n',
          },
          workingDirectory: session.workingDirectory ?? Directory.current.path,
        );
        return CommandResult.message(
          SystemMessage(
            id: const Uuid().v4(),
            timestamp: DateTime.now(),
            text: result,
            type: StatusType.info,
          ),
        );

      case '/review':
        return CommandResult.prompt(
          'Please review the current changes in the codebase and find potential issues, bugs, or improvements.',
        );

      case '/compact':
        return CommandResult.prompt(
          'Please summarize our conversation so far to save context. Be concise and capture all key decisions and open tasks.',
        );

      case '/feedback':
        return CommandResult.message(
          SystemMessage(
            id: const Uuid().v4(),
            timestamp: DateTime.now(),
            text:
                'Feedback and logs have been sent to the developers. Thank you!',
            type: StatusType.info,
          ),
        );

      case '/mcp':
        final tools = [
          'edit_file (write_file)',
          'read_file',
          'list_files (ls)',
          'run_command (bash)',
        ];
        return CommandResult.message(
          SystemMessage(
            id: const Uuid().v4(),
            timestamp: DateTime.now(),
            text: 'Available Tools:\n- ${tools.join('\n- ')}',
            type: StatusType.info,
          ),
        );

      case '/help':
        const helpText =
            '📋 Available Commands:\n\n'
            'Slash Commands:\n'
            '  /connect <agent>  Connect to an agent (claude, codex, local)\n'
            '  /new              Start a new empty session\n'
            '  /init             Create AGENTS.md with instructions\n'
            '  /review           Ask agent to review current changes\n'
            '  /compact          Summarize conversation to save context\n'
            '  /mcp              List available tools\n'
            '  /feedback         Send feedback/logs\n'
            '  /help             Show this help\n\n'
            'Context Mentions:\n'
            '  @filename         Add file contents to context\n'
            '  @folder:path      Add folder contents (max 20 files, 50KB)\n'
            '  @git              Add git diff to context\n'
            '  @git:staged       Add staged changes\n'
            '  @git:status       Add git status\n'
            '  @git:log          Add last 10 commits\n\n'
            'Shell Commands:\n'
            '  !<command>        Execute shell command immediately\n\n'
            '💡 Tip: Select a profile in the sidebar to customize agent behavior';
        return CommandResult.message(
          SystemMessage(
            id: const Uuid().v4(),
            timestamp: DateTime.now(),
            text: helpText,
            type: StatusType.info,
          ),
        );

      default:
        return null; // Unknown command, let it pass through
    }
  }
}

/// Result of processing a command
sealed class CommandResult {
  const CommandResult();

  /// Command wants to create a new session
  factory CommandResult.createSession(String name, String? command) =
      CreateSessionResult;

  /// Command produced a message to display
  factory CommandResult.message(ChatMessage message) = MessageResult;

  /// Command wants to modify the prompt text and continue
  factory CommandResult.prompt(String text) = PromptResult;
}

class CreateSessionResult extends CommandResult {
  final String name;
  final String? command;
  const CreateSessionResult(this.name, this.command);
}

class MessageResult extends CommandResult {
  final ChatMessage message;
  const MessageResult(this.message);
}

class PromptResult extends CommandResult {
  final String text;
  const PromptResult(this.text);
}
