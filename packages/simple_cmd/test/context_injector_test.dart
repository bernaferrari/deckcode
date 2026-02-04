import 'dart:io';
import 'package:test/test.dart';
import 'package:simple_cmd/terminal/logic/context_injector.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('context_injector_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ContextInjector', () {
    group('injectFileContext', () {
      test('injects file content for @mention', () async {
        final file = File('${tempDir.path}/test.txt');
        await file.writeAsString('Hello from file!');

        final result = await ContextInjector.injectFileContext(
          'Check @test.txt please',
          tempDir.path,
        );

        expect(result, contains('Hello from file!'));
        expect(result, contains('<file path="test.txt">'));
      });

      test('skips sensitive files', () async {
        final file = File('${tempDir.path}/.env');
        await file.writeAsString('SECRET=password123');

        final result = await ContextInjector.injectFileContext(
          'Check @.env',
          tempDir.path,
        );

        expect(result, contains('[Skipped: potentially sensitive file]'));
        expect(result, isNot(contains('SECRET')));
      });

      test('handles non-existent files gracefully', () async {
        final result = await ContextInjector.injectFileContext(
          'Check @nonexistent.txt',
          tempDir.path,
        );

        expect(result, isEmpty);
      });

      test('handles files too large', () async {
        final file = File('${tempDir.path}/large.txt');
        // Create a 200KB file
        await file.writeAsString('x' * (200 * 1024));

        final result = await ContextInjector.injectFileContext(
          'Check @large.txt',
          tempDir.path,
        );

        expect(result, contains('[File too large:'));
      });
    });

    group('injectFolderContext', () {
      test('injects folder contents', () async {
        await File('${tempDir.path}/folder/a.txt').create(recursive: true);
        await File('${tempDir.path}/folder/a.txt').writeAsString('File A');
        await File('${tempDir.path}/folder/b.txt').writeAsString('File B');

        final result = await ContextInjector.injectFolderContext(
          '@folder:folder',
          tempDir.path,
        );

        expect(result, contains('<folder path="folder">'));
        expect(result, contains('File A'));
      });

      test('skips binary files', () async {
        await File('${tempDir.path}/folder/image.png').create(recursive: true);
        await File('${tempDir.path}/folder/text.txt').writeAsString('Text');

        final result = await ContextInjector.injectFolderContext(
          '@folder:folder',
          tempDir.path,
        );

        expect(result, contains('Text'));
        expect(result, isNot(contains('image.png')));
      });
    });

    group('sensitive patterns', () {
      test('blocks .env files', () {
        expect(
          ContextInjector.sensitivePatterns.any((p) => '.env'.contains(p)),
          isTrue,
        );
      });

      test('blocks id_rsa files', () {
        expect(
          ContextInjector.sensitivePatterns.any((p) => 'id_rsa'.contains(p)),
          isTrue,
        );
      });

      test('blocks credentials files', () {
        expect(
          ContextInjector.sensitivePatterns.any(
            (p) => 'credentials.json'.contains(p),
          ),
          isTrue,
        );
      });
    });
  });
}
