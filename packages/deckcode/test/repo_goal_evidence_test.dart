import 'dart:io';
import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'a staged edit, a branch switch, and a new commit have distinct evidence',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-git');
      addTearDown(() => dir.delete(recursive: true));
      Future<void> git(List<String> args) async {
        final result = await Process.run('git', [
          '-c',
          'user.name=Fixture',
          '-c',
          'user.email=fixture@example.invalid',
          '-c',
          'commit.gpgsign=false',
          ...args,
        ], workingDirectory: dir.path);
        expect(result.exitCode, 0, reason: result.stderr.toString());
      }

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
}
