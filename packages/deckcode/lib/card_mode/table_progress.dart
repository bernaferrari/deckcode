import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'card_deck.dart';
import 'dealer.dart';

/// What the player has earned across sessions: Jokers, habits the table has
/// noticed, combos found, and goals cleared.
class TableProgress {
  final Set<String> ownedJokers;

  /// Owned rules the player has switched off.
  final Set<String> offJokers;
  final Map<String, int> habits;
  final Map<String, int> declinedAt;
  final Set<String> combos;
  final int goalsCleared;
  final Set<String> pins;
  final Map<String, String> projectDecks;
  final Map<String, String> recentHands;
  final Map<String, PromptCard> forged;
  final Set<String> favorites;
  final bool sound;
  final bool showRewards;
  final bool practiced;
  final int verifiedHands;
  final Map<String, List<PromptCard>> savedHands;

  const TableProgress({
    this.ownedJokers = Dealer.startingJokers,
    this.offJokers = const {},
    this.habits = const {},
    this.declinedAt = const {},
    this.combos = const {},
    this.goalsCleared = 0,
    this.pins = const {},
    this.projectDecks = const {},
    this.recentHands = const {},
    this.forged = const {},
    this.favorites = const {},
    this.sound = false,
    this.showRewards = true,
    this.practiced = false,
    this.verifiedHands = 0,
    this.savedHands = const {},
  });

  TableProgress copyWith({
    Set<String>? ownedJokers,
    Set<String>? offJokers,
    Map<String, int>? habits,
    Map<String, int>? declinedAt,
    Set<String>? combos,
    int? goalsCleared,
    Set<String>? pins,
    Map<String, String>? projectDecks,
    Map<String, String>? recentHands,
    Map<String, PromptCard>? forged,
    Set<String>? favorites,
    bool? sound,
    bool? showRewards,
    bool? practiced,
    int? verifiedHands,
    Map<String, List<PromptCard>>? savedHands,
  }) => TableProgress(
    ownedJokers: ownedJokers ?? this.ownedJokers,
    offJokers: offJokers ?? this.offJokers,
    habits: habits ?? this.habits,
    declinedAt: declinedAt ?? this.declinedAt,
    combos: combos ?? this.combos,
    goalsCleared: goalsCleared ?? this.goalsCleared,
    pins: pins ?? this.pins,
    projectDecks: projectDecks ?? this.projectDecks,
    recentHands: recentHands ?? this.recentHands,
    forged: forged ?? this.forged,
    favorites: favorites ?? this.favorites,
    sound: sound ?? this.sound,
    showRewards: showRewards ?? this.showRewards,
    practiced: practiced ?? this.practiced,
    verifiedHands: verifiedHands ?? this.verifiedHands,
    savedHands: savedHands ?? this.savedHands,
  );

  Map<String, Object> toJson() => {
    'ownedJokers': ownedJokers.toList(),
    'offJokers': offJokers.toList(),
    'habits': habits,
    'declinedAt': declinedAt,
    'combos': combos.toList(),
    'goalsCleared': goalsCleared,
    'pins': pins.toList(),
    'sound': sound,
    'showRewards': showRewards,
    'practiced': practiced,
    'verifiedHands': verifiedHands,
    'favorites': favorites.toList(),
    'projectDecks': projectDecks,
    'recentHands': recentHands,
    'forged': [for (final card in forged.values) encodeCard(card)],
    'savedHands': {
      for (final e in savedHands.entries)
        e.key: [for (final card in e.value) encodeCard(card)],
    },
  };

  static Object encodeCard(PromptCard card) => card.source == CardSource.forged
      ? {
          'id': card.id,
          'title': card.title,
          'subtitle': card.subtitle,
          'prompt': card.prompt,
          'suit': card.suit.index,
          'emoji': card.emoji,
        }
      : card.id;

  static PromptCard decodeCard(dynamic value) {
    if (value is String) return fullDeck.firstWhere((card) => card.id == value);
    if (value is! Map ||
        value['id'] is! String ||
        !(value['id'] as String).startsWith('custom_') ||
        value['title'] is! String ||
        (value['emoji'] != null &&
            (value['emoji'] is! String || value['emoji'].length > 24)) ||
        value['prompt'] is! String ||
        value['title'].trim().isEmpty ||
        value['prompt'].trim().isEmpty) {
      throw const FormatException('Invalid custom card');
    }
    return PromptCard.custom(
      title: value['title'],
      prompt: value['prompt'],
      emoji: value['emoji'] ?? '✨',
      subtitle: value['subtitle'],
      suit: CardSuit.values[value['suit']],
    ).copyWith(id: value['id']);
  }

  factory TableProgress.fromJson(Map<String, dynamic> json) {
    Map<String, int> counts(Object? raw) => {
      if (raw is Map)
        for (final e in raw.entries)
          if (e.value is num) e.key.toString(): (e.value as num).toInt(),
    };
    Set<String> names(Object? raw) => {
      if (raw is List)
        for (final v in raw) v.toString(),
    };
    final hands = <String, List<PromptCard>>{};
    if (json['savedHands'] case final Map raw) {
      for (final e in raw.entries) {
        if (e.key is! String || e.value is! List) continue;
        try {
          final cards = [
            for (final value in e.value as List) decodeCard(value),
          ];
          if (cards.isNotEmpty &&
              cards.length <= 4 &&
              cards.toSet().length == cards.length) {
            hands[e.key] = cards;
          }
        } catch (_) {
          /* A removed card cannot silently shorten a saved plan. */
        }
      }
    }
    final forged = <String, PromptCard>{};
    if (json['forged'] case final List list) {
      for (final value in list) {
        try {
          final card = decodeCard(value);
          if (card.source == CardSource.forged) forged[card.id] = card;
        } catch (_) {
          continue;
        }
      }
    }
    return TableProgress(
      sound: json['sound'] == true,
      showRewards: json['showRewards'] != false,
      practiced: json['practiced'] == true,
      verifiedHands: json['verifiedHands'] as int? ?? 0,
      recentHands: {
        if (json['recentHands'] case final Map recent)
          for (final e in recent.entries)
            if (e.key is String && hands.containsKey(e.value)) e.key: e.value,
      },
      projectDecks: {
        if (json['projectDecks'] case final Map decks)
          for (final e in decks.entries)
            if (e.key is String && e.value is String) e.key: e.value,
      },
      favorites: names(json['favorites']).where(hands.containsKey).toSet(),
      forged: forged,
      pins: names(
        json['pins'],
      ).where((id) => fullDeck.any((c) => c.id == id)).take(2).toSet(),
      savedHands: hands,
      ownedJokers: json.containsKey('ownedJokers')
          ? names(json['ownedJokers'])
          : Dealer.startingJokers,
      offJokers: names(json['offJokers']),
      habits: counts(json['habits']),
      declinedAt: counts(json['declinedAt']),
      combos: {
        for (final n in names(json['combos']))
          ComboDetector.legacyNames[n] ?? n,
      },
      goalsCleared: (json['goalsCleared'] as num?)?.toInt() ?? 0,
    );
  }

  static const _key = 'deckcode.progress.v1';

  static Future<TableProgress> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return const TableProgress();
      return TableProgress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const TableProgress();
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(toJson()));
    } catch (_) {
      // Progress is a nicety; never break play over it.
    }
  }
}

/// All open tables share the same earned rules and preferences.
final tableProgressProvider = NotifierProvider<ProgressStore, TableProgress>(
  ProgressStore.new,
);

class ProgressStore extends Notifier<TableProgress> {
  late Future<void> ready;
  @override
  TableProgress build() {
    ready = TableProgress.load().then((saved) {
      if (ref.mounted) state = saved;
    });
    return const TableProgress();
  }

  void replace(TableProgress next) {
    state = next;
    next.save();
  }
}

/// Finds agent skills (folders holding a SKILL.md) in the project and the
/// user's home, and the project's own rules file.
class SkillLibrary {
  static const _roots = [
    '.cursor/skills',
    '.claude/skills',
    '.agents/skills',
    '.codex/skills',
  ];
  static const rulesFiles = ['AGENTS.md', 'CLAUDE.md', '.cursorrules'];

  static Future<List<SkillInfo>> scan(String? projectDir) async {
    final home = Platform.environment['HOME'];
    final seen = <String>{};
    final out = <SkillInfo>[];
    Future<void> visit(String base, {required bool inProject}) async {
      for (final root in _roots) {
        final dir = Directory('$base/$root');
        try {
          if (!await dir.exists()) continue;
          await for (final entry in dir.list(followLinks: true)) {
            if (entry is! Directory) continue;
            final file = File('${entry.path}/SKILL.md');
            if (!await file.exists()) continue;
            final skill = parse(
              await file.readAsString(),
              path: file.path,
              inProject: inProject,
            );
            if (skill != null && seen.add(skill.name)) out.add(skill);
          }
        } catch (_) {
          // Unreadable folders are skipped.
        }
      }
    }

    if (projectDir != null) await visit(projectDir, inProject: true);
    if (home != null && home != projectDir) {
      await visit(home, inProject: false);
    }
    return out;
  }

  /// Reads `name` and `description` from SKILL.md front matter.
  static SkillInfo? parse(
    String text, {
    required String path,
    bool inProject = false,
  }) {
    final match = RegExp(r'^---\s*\n([\s\S]*?)\n---').firstMatch(text);
    if (match == null) return null;
    String? field(String key) {
      final m = RegExp(
        '^$key:\\s*(.+)\$',
        multiLine: true,
      ).firstMatch(match.group(1)!);
      final v = m?.group(1)?.trim();
      if (v == null || v.isEmpty) return null;
      return v.replaceAll(RegExp(r'''^["']|["']$'''), '');
    }

    final name = field('name');
    final description = field('description');
    if (name == null || description == null) return null;
    return SkillInfo(
      name: name,
      description: description,
      path: path,
      inProject: inProject,
    );
  }

  static Future<String?> rulesFile(String? projectDir) async {
    if (projectDir == null) return null;
    for (final name in rulesFiles) {
      if (await File('$projectDir/$name').exists()) return name;
    }
    return null;
  }
}
