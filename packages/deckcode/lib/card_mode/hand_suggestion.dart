import 'card_deck.dart';
import 'repo_radar.dart';
import 'goal_engine.dart';

/// A short plan that can be inspected and changed before it is sent.
/// Never stage a commit, a push or an affirmative reply as a default.
class HandSuggestion {
  final String title;
  final String why;
  final List<PromptCard> cards;
  const HandSuggestion(this.title, this.why, this.cards);

  static HandSuggestion? choose({
    required RepoSnapshot repo,
    required List<PromptCard> hand,
    TableGoal? goal,
    String? recentName,
    List<PromptCard>? recentCards,
  }) {
    final available = {for (final card in hand) card.id: card};
    PromptCard builtin(String id) =>
        available[id] ?? fullDeck.firstWhere((c) => c.id == id);
    for (final id in ['repo_fail', 'repo_conflicts', 'loot_return']) {
      if (available[id] case final card?) {
        return HandSuggestion(card.title, card.subtitle, [card]);
      }
    }
    if (goal != null && goal.failedChecks.isNotEmpty) {
      final check = goal.failedChecks.first;
      final card = PromptCard(
        id: 'goal_check',
        suit: CardSuit.diamonds,
        rank: CardRank.ace,
        role: CardRole.verify,
        source: CardSource.repo,
        title: 'Recheck failure',
        subtitle: 'Still open',
        emoji: '♦',
        prompt:
            'Rerun the failed check $check and report the result. Do not edit files.',
      );
      return HandSuggestion('Recheck a failed command', check, [card]);
    }
    for (final prefix in [
      'loot_fix_',
      'loot_prove_',
      'loot_review_',
      'loot_edges_',
    ]) {
      final card = hand.where((card) => card.id.startsWith(prefix)).firstOrNull;
      if (card != null) {
        return HandSuggestion(card.title, card.subtitle, [card]);
      }
    }
    if (repo.hasChanges) {
      for (final id in ['repo_auth', 'repo_api', 'repo_commits']) {
        if (available[id] case final card?) {
          return HandSuggestion(card.title, card.subtitle, [card]);
        }
      }
      if (repo.untrackedCount > 0) {
        if (available['repo_review'] case final review?) {
          return HandSuggestion('Review the working tree', repo.shortSummary, [
            review,
          ]);
        }
      }
      final staged = repo.stagedFileCount > 0;
      final unstaged = (repo.unstagedStat ?? '').isNotEmpty || !staged;
      return HandSuggestion(
        staged && unstaged
            ? 'Review both diffs'
            : staged
            ? 'Review staged changes'
            : 'Review changes',
        repo.shortSummary,
        [
          if (staged) builtin('clubs_staged'),
          if (unstaged) builtin('clubs_diff'),
          builtin('diamonds_review'),
        ],
      );
    }
    if (recentName != null && recentCards != null && recentCards.isNotEmpty) {
      return HandSuggestion(
        recentName,
        'Last saved hand played in this folder',
        recentCards,
      );
    }
    if (repo.isGitRepo) {
      return HandSuggestion(
        'Catch up on this branch',
        repo.branch ?? 'Working tree clean',
        [builtin('clubs_log')],
      );
    }
    return null;
  }
}
