import 'dart:io';
import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:flutter_test/flutter_test.dart';

import 'git_fixture.dart';

void main() {
  test(
    'a staged edit, a branch switch, and a new commit have distinct evidence',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-git');
      addTearDown(() => dir.delete(recursive: true));
      final git = fixtureGit(dir);
      await git(['init', '-b', 'main']);
      final file = File('${dir.path}/sample');
      file.writeAsStringSync('first\n');
      await git(['add', 'sample']);
      await git(['commit', '-m', 'first']);
      await git(['switch', '-c', 'other']);
      await git(['commit', '--allow-empty', '-m', 'other tip']);
      await git(['switch', 'main']);
      final goal = GoalEngine.goalOptions(
        await RepoRadar.inspect(dir.path),
      ).last;
      await git(['switch', 'other']);
      expect(
        GoalEngine.checkRepo(
          goal,
          await RepoRadar.inspect(dir.path),
        ).needs(GoalCheckKind.commit),
        isTrue,
      );
      await git(['switch', 'main']);
      file.writeAsStringSync('second\n');
      expect(
        (await RepoRadar.inspect(dir.path)).unstagedStat,
        contains('1 file changed'),
      );
      final signature = (await RepoRadar.inspect(dir.path)).changeSignature;
      expect(signature, isNotNull);
      await git(['add', 'sample']);
      final staged = await RepoRadar.inspect(dir.path);
      expect(staged.changeSignature, signature);
      expect(staged.stagedFileCount, 1);
      expect(staged.unstagedStat, isEmpty);
      await git(['commit', '-m', 'second']);
      expect(
        GoalEngine.checkRepo(
          goal,
          await RepoRadar.inspect(dir.path),
        ).needs(GoalCheckKind.commit),
        isFalse,
      );
    },
  );

  test(
    'raw Git paths survive renames, quotes and nested Unicode edits',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-paths');
      addTearDown(() => dir.delete(recursive: true));
      final git = fixtureGit(dir);
      await git(['init']);
      File('${dir.path}/old').writeAsStringSync('original');
      await git(['add', 'old']);
      await git(['commit', '-m', 'first']);
      const renamed = ' new -> "name"\nfile.dart';
      await git(['mv', 'old', renamed]);
      final file = File('${dir.path}/nested/café.dart')
        ..createSync(recursive: true);
      file.writeAsStringSync('first');
      final before = await RepoRadar.inspect(dir.path);
      file.writeAsStringSync('line\n' * 700);
      final after = await RepoRadar.inspect(dir.path);
      expect(
        after.changedFiles,
        unorderedEquals([renamed, 'nested/café.dart']),
      );
      expect(after.stagedFileCount, 1);
      expect(after.changedFileCount, 2);
      expect(after.untrackedCount, 1);
      expect(after.changeSignature, isNot(before.changeSignature));
      expect(after.bigFiles.single.path, 'nested/café.dart');
    },
  );

  test(
    'repo suggestions and check evidence stay inside the selected folder',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-subproject');
      addTearDown(() => dir.delete(recursive: true));
      final git = fixtureGit(dir);
      await git(['init']);
      final project = Directory('${dir.path}/app')..createSync();
      final sibling = File('${dir.path}/other.dart')
        ..writeAsStringSync('// TODO: outside\n');
      File('${project.path}/main.dart').writeAsStringSync('// TODO: inside\n');
      await git(['add', '.']);
      final before = await RepoRadar.inspect(project.path);
      expect(before.changedFiles, ['app/main.dart']);
      expect(before.todos.single.text, 'inside');
      expect(before.insertions, 1);
      await git(['commit', '-m', 'initial']);
      sibling.writeAsStringSync('// TODO: elsewhere\n');
      final after = await RepoRadar.inspect(project.path);
      expect(after.hasChanges, isFalse);
      expect(after.todos, isEmpty);
      expect(after.unstagedStat, isEmpty);
      expect(after.root, dir.resolveSymbolicLinksSync());
    },
  );
}
