import 'dart:io';
import 'package:test/test.dart';
import 'package:simple_cmd/terminal/logic/tool_executor.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('tool_executor_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ToolExecutor', () {
    group('write_file', () {
      test('creates file with content', () async {
        final result = await ToolExecutor.execute('write_file', {
          'path': 'test.txt',
          'content': 'Hello, World!',
        }, workingDirectory: tempDir.path);

        expect(result, contains('Successfully wrote'));
        final file = File('${tempDir.path}/test.txt');
        expect(await file.exists(), isTrue);
        expect(await file.readAsString(), equals('Hello, World!'));
      });

      test('creates parent directories', () async {
        final result = await ToolExecutor.execute('write_file', {
          'path': 'nested/dir/test.txt',
          'content': 'Nested content',
        }, workingDirectory: tempDir.path);

        expect(result, contains('Successfully wrote'));
        final file = File('${tempDir.path}/nested/dir/test.txt');
        expect(await file.exists(), isTrue);
      });

      test('returns error if path is missing', () async {
        final result = await ToolExecutor.execute('write_file', {
          'content': 'test',
        }, workingDirectory: tempDir.path);

        expect(result, contains('Error'));
        expect(result, contains('path'));
      });

      test('returns error if content is missing', () async {
        final result = await ToolExecutor.execute('write_file', {
          'path': 'test.txt',
        }, workingDirectory: tempDir.path);

        expect(result, contains('Error'));
        expect(result, contains('content'));
      });
    });

    group('read_file', () {
      test('reads existing file', () async {
        final file = File('${tempDir.path}/read_test.txt');
        await file.writeAsString('Test content');

        final result = await ToolExecutor.execute('read_file', {
          'path': 'read_test.txt',
        }, workingDirectory: tempDir.path);

        expect(result, equals('Test content'));
      });

      test('returns error for non-existent file', () async {
        final result = await ToolExecutor.execute('read_file', {
          'path': 'nonexistent.txt',
        }, workingDirectory: tempDir.path);

        expect(result, contains('Error'));
        expect(result, contains('not found'));
      });
    });

    group('list_files', () {
      test('lists directory contents', () async {
        await File('${tempDir.path}/file1.txt').create();
        await File('${tempDir.path}/file2.txt').create();
        await Directory('${tempDir.path}/subdir').create();

        final result = await ToolExecutor.execute('list_files', {
          'path': '.',
        }, workingDirectory: tempDir.path);

        expect(result, contains('file1.txt'));
        expect(result, contains('file2.txt'));
        expect(result, contains('subdir/'));
      });

      test('directories sorted first', () async {
        await File('${tempDir.path}/zebra.txt').create();
        await Directory('${tempDir.path}/alpha').create();

        final result = await ToolExecutor.execute('list_files', {
          'path': '.',
        }, workingDirectory: tempDir.path);

        final lines = result.split('\n');
        expect(lines.first, equals('alpha/'));
      });
    });

    group('run_command', () {
      test('executes simple command', () async {
        final result = await ToolExecutor.execute('run_command', {
          'command': 'echo hello',
        }, workingDirectory: tempDir.path);

        expect(result.trim(), equals('hello'));
      });

      test('handles command with quoted arguments', () async {
        final result = await ToolExecutor.execute('run_command', {
          'command': 'echo "hello world"',
        }, workingDirectory: tempDir.path);

        expect(result.trim(), contains('hello world'));
      });

      test('returns error for missing command', () async {
        final result = await ToolExecutor.execute(
          'run_command',
          {},
          workingDirectory: tempDir.path,
        );

        expect(result, contains('Error'));
        expect(result, contains('command'));
      });
    });

    group('unknown tool', () {
      test('returns error for unknown tool', () async {
        final result = await ToolExecutor.execute(
          'unknown_tool',
          {},
          workingDirectory: tempDir.path,
        );

        expect(result, contains('Error'));
        expect(result, contains('Unknown tool'));
      });
    });

    group('path resolution', () {
      test('handles absolute paths', () async {
        final absPath = '${tempDir.path}/absolute.txt';
        final result = await ToolExecutor.execute('write_file', {
          'path': absPath,
          'content': 'absolute',
        }, workingDirectory: '/some/other/path');

        expect(result, contains('Successfully wrote'));
        expect(await File(absPath).exists(), isTrue);
      });

      test('handles home directory paths', () async {
        // This test just verifies the ~ expansion doesn't crash
        final result = await ToolExecutor.execute('read_file', {
          'path': '~/nonexistent_test_file.txt',
        }, workingDirectory: tempDir.path);

        // Should either read successfully or return file not found (not crash)
        expect(result, anyOf(contains('Error'), isA<String>()));
      });
    });
  });
}
