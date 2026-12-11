import 'dart:io';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/card_mode/turn_state.dart';
import 'package:deckcode/terminal/logic/prompt_resolver.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

ToolCallMessage tool(String name, {bool failed = false, String? kind}) =>
    ToolCallMessage(
      id: name,
      timestamp: DateTime(2026),
      toolName: name,
      kind: kind,
      callId: name,
      status: failed ? ToolCallStatus.failed : ToolCallStatus.completed,
    );
PromptCard card(String id) => fullDeck.firstWhere((c) => c.id == id);

void main() {
  final edit = tool('Update source', kind: 'edit');
  final check = tool('flutter test');
  final land = GoalEngine.goalOptions(
    const RepoSnapshot(isGitRepo: true, head: 'a', changedFileCount: 2),
  ).first;
  test('checking before an edit does not verify that edit', () {
    final events = [check, edit];
    final report = TurnReport.fromHistory(events);
    expect(report.editedSinceCheck, isTrue);
    expect(report.verified, isFalse);
    expect(HandScore.ofTurn(events).multItems, isEmpty);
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
  test('repeated edits and extra rules cannot outscore a tested fix', () {
    final repeated = HandScore.ofTurn(List.filled(6, edit), activeRules: 5);
    expect(repeated.total, HandScore.ofTurn([edit]).total);
    expect(HandScore.ofTurn([edit, check]).total, greaterThan(repeated.total));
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
        reviewed: true,
        passedCommands: ['flutter test'],
      ),
      ok: true,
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
  test('order, not suit count, determines post-change checks', () {
    final diff = card('clubs_diff'),
        fix = card('spades_fix'),
        bugs = card('diamonds_bugs'),
        tests = card('diamonds_tests');
    expect(ComboDetector.evaluate([diff, bugs, fix]).name, 'Hunt & Fix');
    expect(ComboDetector.evaluate([diff, fix, tests]).name, 'Safe Ship');
    expect(
      ComboDetector.evaluate([diff, fix, tests, card('hearts_ui')]).name,
      isNot('Full House'),
    );
    expect(
      ComboDetector.evaluate([
        diff,
        card('clubs_status'),
        fix,
        card('hearts_ui'),
      ]).name,
      isNot('Full House'),
    );
    expect(ComboDetector.upgrade([diff, bugs, fix])?.title, 'Add Tests');
  });
  test('a context-only hand inspects each attachment once', () async {
    final combo = ComboDetector.evaluate([
      card('clubs_diff'),
      card('clubs_status'),
    ]);
    expect(combo.stepCount, 1);
    final input = combo.request(combo.steps.single, [], note: 'Check this');
    expect('@git '.allMatches(input), hasLength(1));
    expect(input, contains('Check this'));
    final dir = await Directory.systemTemp.createTemp('context-test');
    addTearDown(() => dir.delete(recursive: true));
    await Process.run('git', ['init', '-q'], workingDirectory: dir.path);
    final resolved = await resolvePrompt(
      '$input @git @git:diff @git:status',
      dir.path,
    );
    expect('<git command="git diff">'.allMatches(resolved), hasLength(1));
    expect(
      '<git command="git status --short">'.allMatches(resolved),
      hasLength(1),
    );
  });
}
