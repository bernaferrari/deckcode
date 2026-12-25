import 'package:deckcode/card_mode/turn_timeline.dart';
import 'dart:io';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/terminal/logic/prompt_resolver.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

ToolCallMessage tool(
  String name, {
  bool failed = false,
  String? kind,
  String? output,
}) => ToolCallMessage(
  id: name,
  timestamp: DateTime(2026),
  toolName: name,
  kind: kind,
  output: output,
  callId: name,
  status: failed ? ToolCallStatus.failed : ToolCallStatus.completed,
);
AgentMessage says(String text) => AgentMessage(
  id: text,
  timestamp: DateTime(2026),
  agentName: 'test',
  text: text,
);
PromptCard card(String id) => fullDeck.firstWhere((c) => c.id == id);

void main() {
  final edit = tool('Update source', kind: 'edit');
  final check = tool('flutter test');
  test('interrupted work remains inspectable', () {
    final timeline = TurnTimeline();
    UserMessage user(String id) =>
        UserMessage(id: id, timestamp: DateTime(2026), text: 'verify');
    final first = [user('1'), check];
    timeline.update(first, working: true);
    timeline.update(first, working: false);
    final fold = timeline.entries.whereType<WorkFold>().single;
    final next = [...first, user('2'), check];
    timeline.update(next, working: true);
    expect(timeline.entries.whereType<WorkFold>().single, same(fold));
    final stop = SystemMessage(
      id: 'stop',
      timestamp: DateTime(2026),
      text: 'Stopped',
      endsTurnEarly: true,
    );
    timeline.update([...next, stop], working: false);
    expect(timeline.entries.whereType<WorkFold>().last.tools, 1);
    expect(timeline.entries.last, same(stop));
  });
  final land = GoalEngine.goalOptions(
    const RepoSnapshot(isGitRepo: true, head: 'a', changedFileCount: 2),
  ).first;
  test(
    'an edit invalidates successes without erasing outstanding failures',
    () {
      final events = [
        tool('flutter test', failed: true),
        edit,
        tool('dart analyze'),
      ];
      final report = TurnReport.fromHistory(events);
      expect(report.verified, isFalse);
      expect(report.failedCommands, ['flutter test']);
      expect(
        GoalEngine.checkTurn(
          land,
          report,
          ok: true,
        ).needs(GoalCheckKind.verify),
        isTrue,
      );
      final repaired = [...events, check];
      expect(TurnReport.fromHistory(repaired).failedTitles, isEmpty);
      expect(TurnReport.fromHistory(repaired).checks.map((m) => m.toolName), [
        'dart analyze',
        'flutter test',
      ]);
    },
  );
  group('a review', () {
    const receipt = 'Review completed: lib/cart.dart. No issues.';
    final read = tool('Read lib/cart.dart', kind: 'read');
    TurnReport report(List<ChatMessage> events) =>
        TurnReport.fromHistory(events);

    test('needs more than the agent saying so', () {
      for (final events in [
        [says(receipt)],
        [read, says('Review completed: no issues.')],
        [read, says('Review completed: lib/other.dart. No issues.')],
        [read, says('I looked at lib/cart.dart.')],
        [tool('Read lib/shopping_cart.dart'), says(receipt)],
        [tool('Read lib/cart.dart', failed: true), says(receipt)],
        [tool('Read test/cart.dart'), says(receipt)],
        [tool('git add lib/cart.dart'), says(receipt)],
        [tool('ls lib/cart.dart'), says(receipt)],
        [
          tool('git diff --stat', output: ' lib/cart.dart | 2 +-'),
          says(receipt),
        ],
        [tool('Read the code'), says('Review completed: Read the code.')],
      ]) {
        expect(report(events).hasReview, isFalse);
      }
      expect(report([says(receipt)]).claimedReview, isTrue);
    });

    test('counts when a named file was read or shown in a diff', () {
      expect(report([read, says(receipt)]).reviewedFiles, {'lib/cart.dart'});
      expect(
        report([
          tool('git diff', output: '+++ b/lib/cart.dart'),
          says(receipt),
        ]).hasReview,
        isTrue,
      );
      expect(
        report([tool('cd app && cat lib/cart.dart'), says(receipt)]).hasReview,
        isTrue,
      );
      expect(
        report([
          tool('Read /work/app/Dockerfile'),
          says('Review completed: Dockerfile. No issues.'),
        ]).hasReview,
        isTrue,
      );
    });

    test('expires when the code changes', () {
      expect(report([read, says(receipt), edit]).hasReview, isFalse);
      expect(report([read, edit, says(receipt)]).hasReview, isFalse);
      expect(report([edit, read, says(receipt)]).hasReview, isTrue);
    });

    test('ticks a goal only for a file in the change', () {
      final done = report([read, says(receipt)]);
      bool needs(List<String> changed) => GoalEngine.checkTurn(
        land,
        done,
        ok: true,
        changedFiles: changed,
      ).needs(GoalCheckKind.review);
      expect(needs(['lib/cart.dart']), isFalse);
      expect(needs(['lib/total.dart']), isTrue);
      expect(needs(['app/lib/cart.dart']), isFalse);
      expect(needs(const []), isTrue, reason: 'no change to compare with');
    });
  });
  test(
    'a question never gets an automatic yes or an implementation suggestion',
    () {
      final cards = Dealer.lootCards(
        const TurnReport(askedQuestion: true, lastAgentText: 'Which target?'),
        const RepoSnapshot(),
        lastPrompt: 'Check',
        turn: 1,
      );
      expect(cards, isEmpty);
    },
  );
  test('a failed check stays the focus ahead of unrelated suggestions', () {
    final cards = Dealer.lootCards(
      TurnReport.fromHistory([edit, tool('dart test', failed: true)]),
      const RepoSnapshot(),
      lastPrompt: 'Fix',
      turn: 1,
    );
    expect(cards.single.prompt, contains('dart test'));
  });
  test('checking before an edit does not verify that edit', () {
    final events = [check, edit];
    final report = TurnReport.fromHistory(events);
    expect(report.editedSinceCheck, isTrue);
    expect(report.verified, isFalse);
    expect(
      Dealer.lootCards(
        report,
        const RepoSnapshot(),
        lastPrompt: 'fix',
        turn: 1,
      ).first.title,
      'Prove it works',
    );
    expect(ToolCallMessage.fromJson(edit.toJson()).kind, 'edit');
    expect(activityOf(tool('Read edit_history.dart')), ToolKind.read);
  });
  test('a rerun must fix the actual failure', () {
    final failed = tool('flutter test', failed: true);
    expect(
      TurnReport.fromHistory([edit, failed, tool('dart analyze')]).verified,
      isFalse,
    );
    expect(TurnReport.fromHistory([edit, failed, check]).verified, isTrue);
  });
  test('later failures and edits reopen checks across turns', () {
    var goal = GoalEngine.checkShell(land, 'flutter test', 0);
    expect(goal.needs(GoalCheckKind.verify), isFalse);
    goal = GoalEngine.checkShell(goal, 'flutter test', 1);
    goal = GoalEngine.checkShell(goal, 'dart analyze', 0);
    expect(goal.needs(GoalCheckKind.verify), isTrue);
    goal = GoalEngine.checkTurn(
      goal,
      const TurnReport(
        verified: true,
        reviewedFiles: {'lib/a.dart'},
        passedCommands: ['flutter test'],
      ),
      ok: true,
      changedFiles: ['lib/a.dart'],
    );
    expect(goal.doneCount, 2);
    goal = GoalEngine.checkTurn(
      goal,
      TurnReport.fromHistory([edit]),
      ok: false,
    );
    expect(goal.doneCount, 0);
    expect(
      GoalEngine.checkTurn(
        goal,
        const TurnReport(lastAgentText: 'Which files should I review?'),
        ok: true,
      ).doneCount,
      0,
    );
  });
  test('a push requires repository confirmation for the intended tip', () {
    const before = RepoSnapshot(
      isGitRepo: true,
      branch: 'main',
      head: 'a',
      ahead: 2,
    );
    final ship = GoalEngine.goalOptions(before).first;
    for (final cmd in [
      'git push --dry-run',
      'git push',
      'git push other topic',
    ]) {
      expect(
        GoalEngine.checkShell(ship, cmd, 0).needs(GoalCheckKind.push),
        isTrue,
      );
    }
    expect(
      GoalEngine.checkRepo(
        ship,
        const RepoSnapshot(
          isGitRepo: true,
          branch: 'main',
          head: 'b',
          ahead: 0,
        ),
      ).needs(GoalCheckKind.push),
      isTrue,
    );
    expect(
      GoalEngine.checkRepo(
        ship,
        const RepoSnapshot(
          isGitRepo: true,
          branch: 'main',
          head: 'a',
          ahead: 0,
        ),
      ).needs(GoalCheckKind.push),
      isFalse,
    );
    expect(GoalEngine.goalOptions(const RepoSnapshot()), isEmpty);
  });
  test('a context-only workflow inspects each attachment once', () async {
    final plan = WorkflowPlan.of([card('clubs_diff'), card('clubs_status')]);
    expect(plan.stepCount, 1);
    final input = plan.request(plan.steps.single, [], note: 'Check this');
    expect('@git '.allMatches(input), hasLength(1));
    expect(input, contains('Check this'));
    final dir = await Directory.systemTemp.createTemp('context-test');
    addTearDown(() => dir.delete(recursive: true));
    await Process.run('git', ['init', '-q'], workingDirectory: dir.path);
    final resolved = await resolvePrompt(
      '$input @git @git:diff @git:status',
      dir.path,
    );
    expect('<git command="git diff -- .">'.allMatches(resolved), hasLength(1));
    expect(
      '<git command="git status --short -- .">'.allMatches(resolved),
      hasLength(1),
    );
  });

  test('directory-scoped failures block goals until retried', () {
    const command = 'cd packages/deckcode && flutter test';
    final events = [
      tool('Bash: $command', failed: true),
      tool('dart analyze'),
      tool('cd other && flutter test'),
    ];
    final report = TurnReport.fromHistory(events);
    expect(report.checkFailed, isTrue);
    expect(report.verified, isFalse);
    final goal = GoalEngine.checkTurn(land, report, ok: true);
    expect(goal.failedChecks, {command});
    expect(goal.needs(GoalCheckKind.verify), isTrue);
    expect(
      GoalEngine.checkShell(goal, command, 0).needs(GoalCheckKind.verify),
      isFalse,
    );
    expect(TurnReport.fromHistory([...events, tool(command)]).verified, isTrue);
  });

  test('common ways to run a check are recognized', () {
    for (final command in [
      'flutter test 2>&1',
      'flutter test > /tmp/out.txt',
      'npm run test:unit',
      'pnpm --filter web test',
      'uv run pytest -v',
      'CI=1 npm test',
      'mvn -q test',
      'dotnet test',
      'npx playwright test',
      'fvm flutter test',
      'bundle exec rspec',
      './gradlew :app:testDebug',
      'go test -v ./...',
    ]) {
      expect(looksLikeVerification(command), isTrue, reason: command);
      expect(
        TurnReport.fromHistory([tool(command, failed: true)]).checkFailed,
        isTrue,
        reason: command,
      );
    }
  });

  test('a command that tests nothing is not a check', () {
    for (final command in [
      'cargo test --no-run',
      'pytest --co',
      'go test -run XXX ./...',
      'eslint -v',
      'flutter build macos',
      'npm run build',
    ]) {
      expect(looksLikeVerification(command), isFalse, reason: command);
    }
  });

  test('a failure behind a pipe or build still counts as a failure', () {
    for (final command in [
      'flutter test 2>&1 | tail -20',
      'dart format . && flutter test',
      'flutter build macos',
    ]) {
      final report = TurnReport.fromHistory([tool(command, failed: true)]);
      expect(report.checkFailed, isTrue, reason: command);
      expect(TurnReport.fromHistory([tool(command)]).verified, isFalse);
    }
    expect(
      TurnReport.fromHistory([tool('ls lib', failed: true)]).checkFailed,
      isFalse,
    );
  });

  test('edits made in the shell cancel earlier passes', () {
    for (final command in [
      'sed -i "" s/a/b/ lib/a.dart',
      'git apply fix.patch',
      'git checkout -- lib/a.dart',
      'dart format .',
      'eslint --fix src',
      'cat > lib/a.dart <<EOF',
      'cd app && rm lib/a.dart',
    ]) {
      final report = TurnReport.fromHistory([check, tool(command)]);
      expect(report.verified, isFalse, reason: command);
      expect(report.edits, 1, reason: command);
    }
    for (final command in [
      'sed -n 1,20p lib/a.dart',
      'git status',
      'git commit -m "Fix rm"',
      'echo done > /tmp/log',
      'dart format --output=none .',
      'grep -rn "sed" lib',
    ]) {
      expect(
        TurnReport.fromHistory([check, tool(command)]).verified,
        isTrue,
        reason: command,
      );
    }
  });

  test('only chains that propagate check results count', () {
    expect(
      looksLikeVerification('cd "My App" && dart analyze && flutter test'),
      isTrue,
    );
    for (final command in [
      'cd app && flutter test || true',
      'flutter test | cat',
      'flutter test; true',
      'cd app && flutter test --help',
      'cd app && echo flutter test',
      'flutter test && echo done',
      'cd app &&',
      'dart test &',
    ]) {
      expect(looksLikeVerification(command), isFalse, reason: command);
    }
  });
}
