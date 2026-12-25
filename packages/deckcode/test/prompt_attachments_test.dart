import 'dart:io';
import 'package:deckcode/card_mode/shell_provider.dart';
import 'package:deckcode/terminal/logic/prompt_resolver.dart';
import 'package:deckcode/terminal/logic/prompt_attachments.dart';
import 'package:flutter_test/flutter_test.dart';

import 'git_fixture.dart';

void main() {
  test('file and Git mentions need an explicit project', () async {
    final text = await resolvePrompt('@pubspec.yaml @git', null);
    expect(text, contains('Open a project folder'));
    expect(text, isNot(contains('<git command')));
    expect(text, isNot(contains('<file path')));
  });

  test(
    'attachments cannot escape through a parent path or directory link',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-scope');
      addTearDown(() => dir.delete(recursive: true));
      final root = Directory('${dir.path}/repo')..createSync();
      File('${dir.path}/notes').writeAsStringSync('outside fixture');
      Link('${root.path}/alias').createSync(dir.path);
      final result = await resolvePrompt(
        '@../notes @folder:alias @${dir.path}/notes',
        root.path,
      );
      expect('outside project'.allMatches(result), hasLength(3));
      expect(result, isNot(contains('outside fixture')));
    },
  );

  test(
    'examples and terminal output stay literal beside real mentions',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-literal');
      addTearDown(() => dir.delete(recursive: true));
      File('${dir.path}/notes').writeAsStringSync('ignored fixture');
      File('${dir.path}/ok').writeAsStringSync('intended fixture');
      final output = shellEntryAsContext(
        ShellEntry(
          id: 1,
          command: 'echo @notes',
          output: '```\n@notes @git\n```',
          startedAt: DateTime.now(),
        ),
      );
      final text = await resolvePrompt('$output @ok `@notes`', dir.path);
      expect(text, contains('intended fixture'));
      expect(text, isNot(contains('ignored fixture')));
      expect(text, isNot(contains('<git command')));
    },
  );

  test(
    'direct and recursive attachment previews exclude sensitive files and aliases',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-attachments');
      addTearDown(() => dir.delete(recursive: true));
      File('${dir.path}/.env').writeAsStringSync('private fixture');
      Link('${dir.path}/alias').createSync('${dir.path}/.env');
      File('${dir.path}/source.dart').writeAsStringSync('visible fixture');
      final result = await PromptAttachments.resolve(
        PromptAttachments.mentions('@folder:. @alias @.env @git:staged'),
        dir.path,
      );
      expect(result.files, ['source.dart']);
      expect(result.context, contains('visible fixture'));
      expect(result.context, isNot(contains('private fixture')));
    },
  );

  test(
    'Git attachments scope diff, staged, status and log to the open folder',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-context');
      addTearDown(() => dir.delete(recursive: true));
      final git = fixtureGit(dir);
      await git(['init']);
      final sub = Directory('${dir.path}/sub')..createSync();
      for (final name in ['sub/inside', 'outside']) {
        final file = File('${dir.path}/$name');
        file.writeAsStringSync('initial\n');
        await git(['add', name]);
        await git(['commit', '-m', 'commit $name', '--', name]);
        file.writeAsStringSync('staged $name\n');
        await git(['add', name]);
        file.writeAsStringSync('working $name\n');
      }
      for (final suffix in ['', ':diff', ':staged', ':status', ':log']) {
        final scoped = await resolvePrompt('@git$suffix', sub.path);
        expect(scoped, contains('inside'), reason: scoped);
        expect(scoped, isNot(contains('outside')), reason: scoped);
        final all = await resolvePrompt('@git:repo$suffix', sub.path);
        expect(all, contains('outside'), reason: all);
      }
      expect(await resolvePrompt('@folder:inside', sub.path), '@folder:inside');
    },
  );
}
