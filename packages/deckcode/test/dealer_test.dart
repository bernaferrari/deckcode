import 'package:flutter_test/flutter_test.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/card_mode/table_progress.dart';
import 'package:deckcode/terminal/models/chat_message.dart';

ToolCallMessage _tool(String title, ToolCallStatus status) => ToolCallMessage(
  id: title,
  timestamp: DateTime(2026),
  toolName: title,
  callId: title,
  status: status,
);

AgentMessage _agent(String text) => AgentMessage(
  id: text,
  timestamp: DateTime(2026),
  text: text,
  agentName: 'a',
);

void main() {
  group('repo cards', () {
    test('a clean repo deals nothing', () {
      expect(
        Dealer.repoCards(const RepoSnapshot(isGitRepo: true, head: 'a')),
        isEmpty,
      );
    });

    test('changes without tests ask for coverage and a review', () {
      const repo = RepoSnapshot(
        isGitRepo: true,
        changedFileCount: 2,
        insertions: 40,
        deletions: 3,
        changedFiles: ['lib/a.dart', 'lib/b.dart'],
      );
      final ids = Dealer.repoCards(repo).map((c) => c.id).toList();
      expect(ids, ['repo_cover', 'repo_review']);
      expect(
        Dealer.repoCards(repo).every((c) => c.source == CardSource.repo),
        isTrue,
      );
    });

    test('a failing command and conflicts come first', () {
      const repo = RepoSnapshot(
        isGitRepo: true,
        changedFileCount: 1,
        conflicted: ['lib/a.dart'],
        changedFiles: ['lib/a.dart'],
      );
      final cards = Dealer.repoCards(
        repo,
        failure: const FailedCommand(command: 'flutter test', exitCode: 1),
      );
      expect(cards.first.id, 'repo_fail');
      expect(cards[1].id, 'repo_conflicts');
      expect(cards.first.prompt, contains('flutter test'));
    });

    test('unpushed commits on a clean tree offer a pull request', () {
      final cards = Dealer.repoCards(
        const RepoSnapshot(isGitRepo: true, ahead: 2),
      );
      expect(cards.single.title, 'Open a pull request');
      expect(cards.single.subtitle, '2 commits not pushed');
    });
  });

  group('turn report and loot', () {
    test('reads edits, checks, and a question from the transcript', () {
      final report = TurnReport.fromHistory([
        _agent('old turn'),
        _tool('edit_file · lib/a.dart', ToolCallStatus.completed),
        _tool('run_command · flutter test', ToolCallStatus.completed),
        _agent('Done. Want me to add docs too?'),
      ], since: 1);
      expect(report.edits, 1);
      expect(report.verified, isTrue);
      expect(report.askedQuestion, isTrue);
    });

    test('distinguishes a quoted prompt from a direct question', () {
      bool asks(String text) =>
          TurnReport.fromHistory([_agent(text)], since: 0).askedQuestion;
      expect(asks('I updated the "Would you like help?" prompt.'), isFalse);
      expect(asks('**Which version should I use?**'), isTrue);
      expect(asks('继续吗？'), isTrue);
    });

    test('a failing check after a passing one is not verified', () {
      final report = TurnReport.fromHistory([
        _tool('dart analyze', ToolCallStatus.completed),
        _tool('run_command · flutter test', ToolCallStatus.failed),
      ]);
      expect(report.verified, isFalse);
      expect(report.failedTitles, ['run_command · flutter test']);
    });

    test('unchecked edits deal "Prove it works"', () {
      final loot = Dealer.lootCards(
        const TurnReport(edits: 2),
        const RepoSnapshot(),
        lastPrompt: 'fix it',
        turn: 3,
      );
      expect(loot.single.title, 'Prove it works');
      expect(loot.every((c) => c.id.endsWith('_3')), isTrue);
      expect(loot.length, lessThanOrEqualTo(Dealer.maxLiveCards));
    });

    test('verified changes deal "Commit it"', () {
      final loot = Dealer.lootCards(
        const TurnReport(
          edits: 1,
          commands: 1,
          verified: true,
          reviewedFiles: {'a.dart'},
        ),
        const RepoSnapshot(isGitRepo: true, changedFileCount: 1),
        lastPrompt: 'x',
        turn: 1,
      );
      expect(loot.map((c) => c.title), contains('Commit it'));
    });

    test('an explanation alone does not imply a request to edit files', () {
      final cards = Dealer.lootCards(
        const TurnReport(lastAgentText: 'Here is how it works.'),
        const RepoSnapshot(),
        lastPrompt: 'Explain',
        turn: 1,
      );
      expect(cards.map((c) => c.title), isNot(contains('Now build it')));
    });
    test('an explicit plan offers to build it', () {
      final loot = Dealer.lootCards(
        const TurnReport(
          lastAgentText: 'Plan\n1. Inspect the settings\n2. Update them.',
        ),
        const RepoSnapshot(),
        lastPrompt: 'explain',
        turn: 1,
      );
      expect(loot.first.title, 'Now build it');
    });
  });

  group('goals', () {
    test('a dirty tree is asked to land the change', () {
      final goals = GoalEngine.goalOptions(
        const RepoSnapshot(isGitRepo: true, head: 'a', changedFileCount: 1),
      );
      expect(goals.first.id, 'goal_land');
      expect(goals, hasLength(1));
    });

    test('checks tick from turns, the shell, and the repo', () {
      var goal = GoalEngine.goalOptions(
        const RepoSnapshot(isGitRepo: true, head: 'a', changedFileCount: 1),
      ).first;

      goal = GoalEngine.checkTurn(
        goal,
        const TurnReport(reviewedFiles: {'a.dart'}),
        ok: true,
        changedFiles: ['a.dart'],
      );
      expect(goal.doneCount, 1);

      goal = GoalEngine.checkShell(goal, 'flutter test', 0);
      expect(goal.needs(GoalCheckKind.verify), isFalse);
      expect(goal.cleared, isFalse);

      goal = GoalEngine.checkRepo(
        goal,
        const RepoSnapshot(isGitRepo: true, head: 'b', headIsCommit: true),
      );
      expect(goal.cleared, isTrue);
    });

    test('verification and commits need evidence on the goal branch', () {
      final goal = GoalEngine.goalOptions(
        const RepoSnapshot(isGitRepo: true, branch: 'main', head: 'old'),
      ).last;
      for (final command in [
        'echo test',
        'git checkout tests',
        'flutter test --help',
        'flutter test || true',
      ]) {
        expect(
          GoalEngine.checkShell(goal, command, 0).needs(GoalCheckKind.verify),
          isTrue,
        );
      }
      expect(
        GoalEngine.checkRepo(
          goal,
          const RepoSnapshot(
            isGitRepo: true,
            branch: 'feature',
            head: 'other',
            headIsCommit: true,
          ),
        ).needs(GoalCheckKind.commit),
        isTrue,
      );
      expect(
        GoalEngine.checkRepo(
          goal,
          const RepoSnapshot(isGitRepo: true, branch: 'main', head: 'older'),
        ).needs(GoalCheckKind.commit),
        isTrue,
      );
    });

    test('a failed turn ticks nothing', () {
      final goal = GoalEngine.goalOptions(
        const RepoSnapshot(isGitRepo: true),
      ).last;
      final after = GoalEngine.checkTurn(
        goal,
        const TurnReport(verified: true),
        ok: false,
      );
      expect(after.doneCount, 0);
    });
  });

  group('jokers', () {
    test('habits cross a threshold, and declining raises the bar', () {
      expect(Dealer.habitsIn('please add tests'), contains('joker_tdd'));
      final first = Dealer.jokerToOffer(
        habitCounts: {'joker_tdd': 3},
        owned: Dealer.startingJokers,
        declinedAt: const {},
      );
      expect(first?.jokerId, 'joker_tdd');
      final afterDecline = Dealer.jokerToOffer(
        habitCounts: {'joker_tdd': 3},
        owned: Dealer.startingJokers,
        declinedAt: {'joker_tdd': 3},
      );
      expect(afterDecline, isNull);
    });

    test('progress survives a round trip', () {
      const p = TableProgress(
        ownedJokers: {'joker_tdd'},
        habits: {'joker_tdd': 4},
        goalsCleared: 2,
      );
      final back = TableProgress.fromJson(p.toJson());
      expect(back.ownedJokers, {'joker_tdd'});
      expect(back.habits['joker_tdd'], 4);
      expect(back.goalsCleared, 2);
    });

    test('progress saved by an older version still loads', () {
      final back = TableProgress.fromJson({
        'combos': ['High Card'],
        'goalsCleared': 3,
      });
      expect(back.goalsCleared, 3);
      expect(back.toJson().containsKey('combos'), isFalse);
    });
  });

  test('TODOs are read from added lines with their line numbers', () {
    const diff = '''
diff --git a/lib/a.dart b/lib/a.dart
+++ b/lib/a.dart
@@ -10,0 +11,2 @@
+  final x = 1;
+  // TODO: handle the empty case
''';
    final todos = RepoRadar.parseAddedTodos(diff);
    expect(todos.single.file, 'lib/a.dart');
    expect(todos.single.line, 12);
    expect(todos.single.text, 'handle the empty case');
  });

  test('skills are read from SKILL.md front matter', () {
    final skill = SkillLibrary.parse(
      '---\nname: frontend-design\ndescription: "Build UI with taste"\n---\nBody',
      path: '/x/SKILL.md',
    );
    expect(skill?.name, 'frontend-design');
    expect(skill?.description, 'Build UI with taste');
    final card = Dealer.skillCard(skill!);
    expect(card.title, 'Frontend Design');
    expect(card.source, CardSource.skill);
    expect(card.prompt, contains('/x/SKILL.md'));
  });
}
