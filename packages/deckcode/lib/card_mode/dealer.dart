import 'goal_engine.dart';
export 'goal_engine.dart';
import 'turn_report.dart';
export 'turn_report.dart';
import 'card_deck.dart';
import 'repo_radar.dart';

/// An agent skill found on disk (a folder with a SKILL.md).
class SkillInfo {
  final String name;
  final String description;
  final String path;

  /// Lives in the project rather than the user's home.
  final bool inProject;

  const SkillInfo({
    required this.name,
    required this.description,
    required this.path,
    this.inProject = false,
  });
}

/// A Joker the table offers because of how the user plays.
class JokerHabit {
  final String jokerId;
  final RegExp pattern;
  final int threshold;
  final String reason;

  JokerHabit(
    this.jokerId,
    String pattern, {
    required this.threshold,
    required this.reason,
  }) : pattern = RegExp(pattern, caseSensitive: false);
}

/// Turns the state of the repo and the last turn into cards and goals.
class Dealer {
  static const handSize = 6;
  static const maxLiveCards = 3;
  static const maxHandSize = 8;

  static final habits = [
    JokerHabit(
      'joker_tdd',
      r'\btests?\b|\btdd\b|coverage',
      threshold: 3,
      reason: 'You keep asking for tests',
    ),
    JokerHabit(
      'joker_staff_rigor',
      r'review|edge case|audit|security|critique',
      threshold: 3,
      reason: 'You review a lot',
    ),
    JokerHabit(
      'joker_zero_deps',
      r'dependenc|\bpackage|\blibrar|\bdeps?\b',
      threshold: 2,
      reason: 'Dependencies keep coming up',
    ),
    JokerHabit(
      'joker_verify',
      r'verify|make sure|run the|confirm|prove',
      threshold: 3,
      reason: 'You always want proof it works',
    ),
  ];

  static const startingJokers = {'joker_min_diff'};

  /// Live cards about the repository, most urgent first.
  static List<PromptCard> repoCards(
    RepoSnapshot repo, {
    FailedCommand? failure,
  }) {
    final out = <PromptCard>[];
    if (failure != null) {
      out.add(
        PromptCard(
          id: 'repo_fail',
          suit: CardSuit.spades,
          rank: CardRank.ace,
          title: 'Make it pass',
          subtitle: '${_clip(failure.command, 22)} exits ${failure.exitCode}',
          prompt:
              'The command `${failure.command}` exits with ${failure.exitCode}. '
              'Find the root cause, fix it, and run `${failure.command}` again '
              'to confirm it passes.\n\nIts output ended with:\n```\n'
              '${_tail(failure.output, 3000)}\n```',
          emoji: '🔥',
          iconId: 'bug',
          source: CardSource.repo,
        ),
      );
    }
    if (!repo.isGitRepo) return out;

    if (repo.conflicted.isNotEmpty) {
      final n = repo.conflicted.length;
      out.add(
        PromptCard(
          id: 'repo_conflicts',
          suit: CardSuit.spades,
          rank: CardRank.ace,
          title: 'Untangle the merge',
          subtitle: n == 1 ? _base(repo.conflicted.first) : '$n files conflict',
          prompt:
              'These files have merge conflicts: ${repo.conflicted.join(', ')}. '
              'Resolve each one so both sides keep their intent, remove every '
              'conflict marker, and run the tests.',
          emoji: '⚔️',
          iconId: 'git_merge',
          source: CardSource.repo,
        ),
      );
    }

    final sensitive = repo.changedFiles
        .where(
          (path) => RegExp(
            r'(^|[/_.-])(auth(?:entication|orization)?|login|oauth|session|permissions?|tokens?|passwords?)([/_.-]|$)',
            caseSensitive: false,
          ).hasMatch(path),
        )
        .toList();
    if (sensitive.isNotEmpty) {
      out.add(
        PromptCard(
          id: 'repo_auth',
          suit: CardSuit.diamonds,
          rank: CardRank.ace,
          title: 'Review access',
          subtitle: _clip(_base(sensitive.first), 22),
          prompt:
              'Review the changes to ${sensitive.take(8).join(", ")} for unintended access, session handling and missing permission checks. Report findings and relevant regression tests. Do not edit files.',
          emoji: '🔐',
          role: CardRole.verify,
          source: CardSource.repo,
        ),
      );
    }
    if (repo.apiChanged) {
      out.add(
        const PromptCard(
          id: 'repo_api',
          suit: CardSuit.diamonds,
          rank: CardRank.king,
          title: 'Find callers',
          subtitle: 'Declaration changed',
          prompt:
              'Inspect the changed declarations in the diff. Identify affected callers, compatibility risks and tests that need updating. Report only, without edits.',
          emoji: '🔍',
          role: CardRole.verify,
          source: CardSource.repo,
        ),
      );
    }
    if (repo.changedFileCount >= 10 ||
        repo.insertions + repo.deletions >= 500) {
      out.add(
        PromptCard(
          id: 'repo_commits',
          suit: CardSuit.hearts,
          rank: CardRank.jack,
          title: 'Plan commits',
          subtitle: '${repo.changedFileCount} files · ${repo.diffStat}',
          prompt:
              'Group the diff into small, independently reviewable commits. Explain the order and list the files and hunks for each. Do not stage or commit anything.',
          emoji: '🗂',
          source: CardSource.repo,
        ),
      );
    }
    if (repo.todos.isNotEmpty) {
      final first = repo.todos.first;
      final list = repo.todos
          .map((t) => '- ${t.file}:${t.line}  ${t.text}')
          .join('\n');
      out.add(
        PromptCard(
          id: 'repo_todo',
          suit: CardSuit.spades,
          rank: CardRank.queen,
          title: repo.todos.length == 1
              ? 'Finish the TODO'
              : 'Finish ${repo.todos.length} TODOs',
          subtitle: '${_base(first.file)}:${first.line}',
          prompt:
              'I left these TODOs in my uncommitted changes:\n$list\n\n'
              'Do them properly, starting with the first. Remove each TODO '
              'once it is done.',
          emoji: '📌',
          iconId: 'push_pin',
          source: CardSource.repo,
        ),
      );
    }

    if (repo.hasChanges) {
      final testsTouched = repo.changedFiles.any(_isTest);
      final sources = repo.changedFiles.where(_isSource).toList();
      if (!testsTouched && sources.isNotEmpty) {
        out.add(
          PromptCard(
            id: 'repo_cover',
            suit: CardSuit.diamonds,
            rank: CardRank.queen,
            title: 'Cover the change',
            subtitle: sources.length == 1
                ? 'No test changes · ${_base(sources.first)}'
                : '${sources.length} files, tests unchanged',
            prompt:
                'These files changed but no tests did: '
                '${sources.take(12).join(', ')}. Add focused tests for the new '
                'behavior and run them.',
            emoji: '🧪',
            iconId: 'flask',
            role: CardRole.verify,
            source: CardSource.repo,
          ),
        );
      }
      out.add(
        PromptCard(
          id: 'repo_review',
          suit: CardSuit.diamonds,
          rank: CardRank.king,
          title: 'Review my change',
          subtitle: repo.shortSummary.replaceFirst(' · ', '\n'),
          prompt:
              'Review tracked changes and untracked source files. Inspect Git status and both staged and unstaged changes like a strict '
              'reviewer: correctness, edge cases, naming, anything missing. '
              'List issues by severity with file and line references.',
          emoji: '🔍',
          iconId: 'magnifying_glass',
          role: CardRole.verify,
          source: CardSource.repo,
        ),
      );
    }

    if (repo.bigFiles.isNotEmpty) {
      final big = repo.bigFiles.first;
      out.add(
        PromptCard(
          id: 'repo_split',
          suit: CardSuit.hearts,
          rank: CardRank.jack,
          title: 'Split a big file',
          // The file on one line, its size on the next: a long name never
          // breaks mid-word.
          subtitle:
              '${_clip(_base(big.path).replaceFirst(RegExp(r'\.\w+$'), ''), 16)}'
              '\n${big.lines} lines',
          prompt:
              '`${big.path}` is ${big.lines} lines. Split it into cohesive '
              'pieces without changing behavior, and keep the public API the '
              'same.',
          emoji: '✂️',
          iconId: 'scissors',
          source: CardSource.repo,
        ),
      );
    }

    if (!repo.hasChanges && (repo.ahead ?? 0) > 0) {
      final n = repo.ahead!;
      out.add(
        PromptCard(
          id: 'repo_ship',
          suit: CardSuit.hearts,
          rank: CardRank.king,
          title: 'Open a pull request',
          subtitle: n == 1 ? '1 commit not pushed' : '$n commits not pushed',
          prompt:
              'Push this branch and open a pull request. Write a clear title '
              'and a description of what the $n new commit${n == 1 ? '' : 's'} '
              'change and how to test them.',
          emoji: '🚀',
          iconId: 'git_pull_request',
          source: CardSource.repo,
        ),
      );
    }
    return out;
  }

  /// Follow-ups to what the agent just did.
  static List<PromptCard> lootCards(
    TurnReport report,
    RepoSnapshot repo, {
    required String lastPrompt,
    required int turn,
  }) {
    final out = <PromptCard>[];
    PromptCard loot(
      String kind, {
      required CardSuit suit,
      required String title,
      required String subtitle,
      required String prompt,
      CardRole role = CardRole.action,
      String iconId = 'lightning',
    }) => PromptCard(
      id: 'loot_${kind}_$turn',
      suit: suit,
      rank: CardRank.king,
      title: title,
      subtitle: subtitle,
      prompt: prompt,
      emoji: '✨',
      iconId: iconId,
      role: role,
      type: CardType.suggested,
      isFoil: true,
      source: CardSource.loot,
    );

    // Only the user knows the answer. Do not offer blanket consent or
    // ask the agent to start unrelated work while it waits.
    if (report.askedQuestion) return const [];
    if (report.checkFailed ||
        report.failedTitles.isNotEmpty && !report.verified) {
      final what =
          report.failedCommands.where(looksLikeVerification).lastOrNull ??
          report.failedTitles.last;
      return [
        loot(
          'fix',
          suit: CardSuit.spades,
          title: 'Fix what broke',
          subtitle: '${_clip(what, 24)} failed',
          prompt:
              'Investigate the failure of $what. Fix its cause and rerun that exact check to confirm the result.',
          iconId: 'bug',
        ),
      ];
    }
    if (report.edits > 0 && !report.verified) {
      return [
        loot(
          'prove',
          suit: CardSuit.diamonds,
          title: 'Prove it works',
          subtitle: 'Changes need a passing check',
          prompt:
              'Verify the latest changes. Run the tests and the '
              'analyzer for what you touched, and fix anything that fails.',
          role: CardRole.verify,
          iconId: 'flask',
        ),
      ];
    }
    if ((report.edits > 0 || (report.verified && repo.hasChanges)) &&
        !report.hasReview) {
      out.add(
        loot(
          'review',
          suit: CardSuit.diamonds,
          title: 'Second look',
          subtitle: repo.hasChanges
              ? repo.shortSummary.replaceFirst(' · ', '\n')
              : 'Fresh eyes on it',
          prompt:
              'Review the change you just made as if someone else wrote it. '
              'Look for bugs, missed cases, and anything you would push back '
              'on. Report the findings with file and line references.',
          role: CardRole.verify,
          iconId: 'magnifying_glass',
        ),
      );
    }
    if (report.edits > 0 && !report.askedQuestion) {
      out.add(
        loot(
          'edges',
          suit: CardSuit.diamonds,
          title: 'Try the edges',
          subtitle: 'Exercise boundary cases',
          prompt:
              'Check the behavior just changed at its boundaries. Try empty inputs, unexpected ordering and failure recovery where relevant. Report reproducible gaps with a minimal test case.',
          role: CardRole.verify,
        ),
      );
    }
    if (report.verified && report.hasReview && repo.hasChanges) {
      out.add(
        loot(
          'commit',
          suit: CardSuit.hearts,
          title: 'Commit it',
          subtitle: 'Checks passed · ${repo.diffStat}',
          prompt:
              'Commit the current changes with a short conventional commit '
              'message that says why, not just what.',
          iconId: 'git_commit',
        ),
      );
    }
    if (!report.didWork &&
        !report.hasReview &&
        report.lastAgentText.isNotEmpty) {
      if (RegExp(
        r'^(?:#{0,4}\s*(?:plan|proposed changes|next steps)\b|1[.)]\s+)',
        multiLine: true,
        caseSensitive: false,
      ).hasMatch(report.lastAgentText)) {
        out.add(
          loot(
            'doit',
            suit: CardSuit.spades,
            title: 'Now build it',
            subtitle: 'Turn the answer into code',
            prompt: 'Good. Now implement what you described, end to end.',
            iconId: 'hammer',
          ),
        );
      }
      out.add(
        PromptCard.repeat(
          lastPrompt: lastPrompt,
          variation: RepeatVariation.deeper,
        ).copyWith(id: 'loot_deeper_$turn'),
      );
    }
    if (out.isEmpty) {
      out.add(
        PromptCard.repeat(
          lastPrompt: lastPrompt,
          variation: RepeatVariation.critique,
        ).copyWith(id: 'loot_critique_$turn'),
      );
    }
    return out.take(maxLiveCards).toList();
  }

  /// The habits a play shows, as Joker ids.
  static Set<String> habitsIn(String text) => {
    for (final h in habits)
      if (h.pattern.hasMatch(text)) h.jokerId,
  };

  /// A Joker worth offering, if a habit crossed its threshold. Declining
  /// pushes the next offer for that Joker out by another threshold.
  static JokerHabit? jokerToOffer({
    required Map<String, int> habitCounts,
    required Set<String> owned,
    required Map<String, int> declinedAt,
  }) {
    for (final h in habits) {
      if (owned.contains(h.jokerId)) continue;
      final count = habitCounts[h.jokerId] ?? 0;
      final bar = (declinedAt[h.jokerId] ?? 0) + h.threshold;
      if (count >= bar) return h;
    }
    return null;
  }

  /// A skill as a foil card.
  static PromptCard skillCard(SkillInfo skill) => PromptCard(
    id: 'skill_${skill.name}',
    suit: CardSuit.special,
    rank: CardRank.ace,
    title: _titleCase(skill.name),
    subtitle: _clip(skill.description, 70),
    prompt:
        'Use the "${skill.name}" skill for this: read ${skill.path} first and '
        'follow it.',
    emoji: '🪄',
    iconId: 'sparkle',
    role: CardRole.action,
    isFoil: true,
    source: CardSource.skill,
  );

  static bool _isTest(String path) {
    final p = path.toLowerCase();
    return p.contains('/test/') ||
        p.startsWith('test/') ||
        p.contains('__tests__') ||
        p.contains('_test.') ||
        p.contains('.test.') ||
        p.contains('.spec.') ||
        p.contains('/tests/');
  }

  static bool _isSource(String path) =>
      RegExp(
        r'\.(dart|ts|tsx|js|jsx|py|go|rs|kt|swift|java|rb|c|cc|cpp|h|cs)$',
      ).hasMatch(path) &&
      !_isTest(path) &&
      !path.endsWith('.g.dart');

  static String _base(String path) => path.split('/').last;

  static String _clip(String s, int max) {
    final one = s.replaceAll('\n', ' ').trim();
    return one.length <= max ? one : '${one.substring(0, max - 1)}…';
  }

  static String _tail(String s, int max) =>
      s.length <= max ? s.trimRight() : '…${s.substring(s.length - max)}';

  static String _titleCase(String slug) => slug
      .split(RegExp(r'[-_\s]+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

/// "4m 12s", "2h 05m", "3d 15h": how long a goal has been running.
String formatGoalTime(Duration d) {
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) {
    return '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';
  }
  if (d.inMinutes > 0) return '${d.inMinutes}m ${d.inSeconds % 60}s';
  return '${d.inSeconds}s';
}
