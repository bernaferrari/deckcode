import 'dart:io';
import 'package:test/test.dart';
import 'package:simple_cmd/terminal/logic/command_handler.dart';
import 'package:simple_cmd/terminal/models/session.dart';
import 'package:simple_cmd/terminal/models/chat_message.dart';

void main() {
  late Session session;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('command_handler_test_');
    session = Session(
      id: 'test-session',
      name: 'Test Session',
      connectionState: ConnectionState.connected,
      workingDirectory: tempDir.path,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('CommandHandler', () {
    group('slash commands', () {
      test('returns null for non-slash input', () async {
        final result = await CommandHandler.process('hello world', session);
        expect(result, isNull);
      });

      test('/help returns system message', () async {
        final result = await CommandHandler.process('/help', session);

        expect(result, isA<MessageResult>());
        final message = (result as MessageResult).message;
        expect(message, isA<SystemMessage>());
        expect((message as SystemMessage).text, contains('Available Commands'));
      });

      test('/new creates new session', () async {
        final result = await CommandHandler.process('/new', session);

        expect(result, isA<CreateSessionResult>());
        expect((result as CreateSessionResult).name, equals('New Session'));
      });

      test('/connect with agent creates session', () async {
        final result = await CommandHandler.process('/connect claude', session);

        expect(result, isA<CreateSessionResult>());
        expect((result as CreateSessionResult).command, equals('claude'));
      });

      test('/review returns prompt result', () async {
        final result = await CommandHandler.process('/review', session);

        expect(result, isA<PromptResult>());
        expect((result as PromptResult).text, contains('review'));
      });

      test('/compact returns prompt result', () async {
        final result = await CommandHandler.process('/compact', session);

        expect(result, isA<PromptResult>());
        expect((result as PromptResult).text, contains('summarize'));
      });

      test('/mcp returns tool list', () async {
        final result = await CommandHandler.process('/mcp', session);

        expect(result, isA<MessageResult>());
        final message = (result as MessageResult).message as SystemMessage;
        expect(message.text, contains('Available Tools'));
        expect(message.text, contains('edit_file'));
      });

      test('/init creates AGENTS.md file', () async {
        final result = await CommandHandler.process('/init', session);

        expect(result, isA<MessageResult>());

        final agentsFile = File('${tempDir.path}/AGENTS.md');
        expect(await agentsFile.exists(), isTrue);

        final content = await agentsFile.readAsString();
        expect(content, contains('Agent Instructions'));
      });

      test('/feedback returns confirmation', () async {
        final result = await CommandHandler.process('/feedback', session);

        expect(result, isA<MessageResult>());
        final message = (result as MessageResult).message as SystemMessage;
        expect(message.text, contains('Feedback'));
      });

      test('unknown slash command returns null', () async {
        final result = await CommandHandler.process('/unknowncommand', session);
        expect(result, isNull);
      });
    });

    group('case insensitivity', () {
      test('/HELP works same as /help', () async {
        final result = await CommandHandler.process('/HELP', session);

        expect(result, isA<MessageResult>());
        final message = (result as MessageResult).message as SystemMessage;
        expect(message.text, contains('Available Commands'));
      });
    });
  });

  group('CommandResult types', () {
    test('CreateSessionResult holds name and command', () {
      final result = CreateSessionResult('My Session', 'claude');

      expect(result.name, equals('My Session'));
      expect(result.command, equals('claude'));
    });

    test('PromptResult holds text', () {
      final result = PromptResult('Review the code');

      expect(result.text, equals('Review the code'));
    });
  });
}
