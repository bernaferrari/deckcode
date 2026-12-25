import 'table_dialog.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../terminal/models/chat_message.dart';
import '../theme/deck_icons.dart';
import 'card_deck.dart';
import 'table_progress.dart';
import 'table_provider.dart';
import 'feedback.dart';

String? repeatSuggestion(
  List<ChatMessage> history,
  Iterable<PromptCard> forged,
) {
  final recent = history.reversed.whereType<UserMessage>().take(20);
  final last = recent.firstOrNull;
  if (last == null || last.hand != null || last.imagePaths.isNotEmpty) {
    return null;
  }
  final text = last.text.trim();
  if (text.length < 12 ||
      text.length > 1000 ||
      text.startsWith('/') ||
      forged.any((c) => c.prompt == text)) {
    return null;
  }
  return recent.where((m) => m.hand == null && m.text.trim() == text).length >=
          2
      ? text
      : null;
}

/// Only include hands explicitly selected for export. No workspace paths,
/// session history, agent commands or house rules are part of the format.
class DeckFile {
  static const limit = 512 * 1024;
  static Uint8List encode(Map<String, List<PromptCard>> hands) {
    final data = utf8.encode(
      const JsonEncoder.withIndent('  ').convert({
        'format': 'deckcode/1',
        'hands': TableProgress(savedHands: hands).toJson()['savedHands'],
      }),
    );
    if (data.length > limit || hands.length > 100 || hands.isEmpty) {
      throw const FormatException('Choose fewer hands.');
    }
    return data;
  }

  static Map<String, List<PromptCard>> read(String text) {
    if (text.length > limit) throw const FormatException('Deck too large');
    final json = jsonDecode(text);
    if (json is! Map ||
        json['format'] != 'deckcode/1' ||
        json['hands'] is! Map) {
      throw const FormatException('Unknown deck');
    }
    final raw = json['hands'] as Map;
    if (raw.isEmpty ||
        raw.length > 100 ||
        raw.keys.any((key) => key.trim().isEmpty)) {
      throw const FormatException('Invalid hands');
    }
    final parsed = TableProgress.fromJson({'savedHands': raw}).savedHands;
    if (parsed.length != raw.length) {
      throw const FormatException('Unknown or duplicate card');
    }
    // Never trust another machine's custom IDs, even when names match.
    return {
      for (final entry in parsed.entries)
        entry.key: [
          for (final card in entry.value)
            if (card.source == CardSource.forged)
              card.copyWith(id: 'custom_${const Uuid().v4()}')
            else
              card,
        ],
    };
  }

  static TableProgress merge(
    TableProgress current,
    Map<String, List<PromptCard>> incoming,
  ) {
    final hands = {...current.savedHands};
    final forged = {...current.forged};
    for (final e in incoming.entries) {
      var name = e.key;
      for (var i = 2; hands.containsKey(name); i++) {
        name = '${e.key} ($i)';
      }
      hands[name] = e.value;
      for (final card in e.value.where((c) => c.source == CardSource.forged)) {
        forged[card.id] = card;
      }
    }
    return current.copyWith(savedHands: hands, forged: forged);
  }
}

const _recipes = {
  'Full House':
      'Combine context, a code change, craft and a check after the change.',
  'Safe Ship': 'Add context, a change and a check after it.',
  'Build & Check': 'Change code, then verify the result.',
  'Hunt & Fix': 'Find Bugs followed by Patch Bug.',
  'Look First': 'Attach context to an action.',
  'Chain': 'Run two or more actions in sequence.',
  'Double Check': 'Play two verification cards together.',
  'Look Around': 'Play only context cards.',
  'Solo': 'Play one action without context.',
};

class CollectionBook extends ConsumerStatefulWidget {
  const CollectionBook({super.key});
  @override
  ConsumerState<CollectionBook> createState() => _CollectionBookState();
}

class _CollectionBookState extends ConsumerState<CollectionBook> {
  String? error;
  final selected = <String>{};
  static const type = XTypeGroup(label: 'Deckcode deck', extensions: ['json']);
  void save(TableProgress next) =>
      ref.read(tableProgressProvider.notifier).replace(next);

  Future<void> share(TableProgress progress) async {
    setState(() => error = null);
    try {
      final bytes = DeckFile.encode({
        for (final e in progress.savedHands.entries)
          if (selected.contains(e.key)) e.key: e.value,
      });
      final location = await getSaveLocation(
        suggestedName: 'hands.deck.json',
        acceptedTypeGroups: [type],
      );
      if (location == null) return;
      await XFile.fromData(
        bytes,
        mimeType: 'application/json',
      ).saveTo(location.path);
      if (mounted) setState(selected.clear);
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not save the deck. Try fewer hands or another folder.',
        );
      }
    }
  }

  Future<void> load() async {
    setState(() => error = null);
    try {
      final file = await openFile(acceptedTypeGroups: [type]);
      if (file == null) return;
      if (await file.length() > DeckFile.limit) throw const FormatException();
      final incoming = DeckFile.read(await file.readAsString());
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => TableDialog(
          title: const Text('Review imported prompts'),
          content: SizedBox(
            width: 520,
            child: ListView(
              shrinkWrap: true,
              children: [
                const Text(
                  'Only add prompts you trust. Importing saves a copy and never runs a hand.',
                ),
                for (final entry in incoming.entries) ...[
                  const Divider(),
                  Text(entry.key, style: Theme.of(ctx).textTheme.titleLarge),
                  for (final card in entry.value)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(card.title),
                      subtitle: SelectableText(card.prompt),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add to collection'),
            ),
          ],
        ),
      );
      if (ok == true && mounted) {
        save(DeckFile.merge(ref.read(tableProgressProvider), incoming));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not import this deck. Choose a valid .deck.json file up to 512 KB.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(tableProgressProvider);
    final table = ref.read(cardTableControllerProvider);
    final theme = Theme.of(context).textTheme;
    return TableDialog(
      title: const Text('My collection'),
      content: SizedBox(
        width: 610,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              '${progress.verifiedHands} verified ${progress.verifiedHands == 1 ? "hand" : "hands"}   ·   ${progress.goalsCleared} ${progress.goalsCleared == 1 ? "goal" : "goals"} cleared   ·   ${progress.combos.length} ${progress.combos.length == 1 ? "combination" : "combinations"} found',
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final name in ComboDetector.allNames)
                  Tooltip(
                    message: _recipes[name]!,
                    child: Chip(
                      avatar: DeckIcon(
                        progress.combos.contains(name)
                            ? DeckGlyph.trophy
                            : DeckGlyph.cards,
                      ),
                      label: Text(name),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: progress.combos.contains(name)
                          ? const Color(0xff715726)
                          : null,
                    ),
                  ),
              ],
            ),
            const Divider(height: 28),
            Text('Saved hands', style: theme.titleMedium),
            Text(
              progress.savedHands.isEmpty
                  ? 'Pick cards, then use Preview to save a hand.'
                  : 'Star a hand for the table. Check hands to export, including their custom prompts.',
            ),
            for (final e in progress.savedHands.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Checkbox(
                  value: selected.contains(e.key),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      selected.add(e.key);
                    } else {
                      selected.remove(e.key);
                    }
                  }),
                ),
                title: Text(e.key),
                subtitle: Text(e.value.map((c) => c.title).join(' → ')),
                onTap: () {
                  table.restoreHand(e.key);
                  Navigator.pop(context);
                },
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: progress.favorites.contains(e.key)
                          ? 'Remove favorite'
                          : 'Favorite',
                      icon: Icon(
                        progress.favorites.contains(e.key)
                            ? Icons.star
                            : Icons.star_outline,
                      ),
                      onPressed: () {
                        final next = {...progress.favorites};
                        if (!next.remove(e.key)) next.add(e.key);
                        save(progress.copyWith(favorites: next));
                      },
                    ),
                    IconButton(
                      tooltip: 'Forget hand',
                      icon: const DeckIcon(DeckGlyph.trash),
                      onPressed: () async {
                        if (await confirm(e.key) && mounted) {
                          selected.remove(e.key);
                          table.forgetHand(e.key);
                        }
                      },
                    ),
                  ],
                ),
              ),
            if (progress.forged.isNotEmpty) ...[
              const Divider(),
              Text('Forged cards', style: theme.titleMedium),
              for (final card in progress.forged.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Text(card.emoji),
                  title: Text(card.title),
                  subtitle: Text(
                    card.prompt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () {
                    table.pullCard(card);
                    Navigator.pop(context);
                  },
                  trailing: IconButton(
                    tooltip: 'Remove from deck',
                    icon: const DeckIcon(DeckGlyph.trash),
                    onPressed: () async {
                      if (await confirm(card.title) && mounted) {
                        final current = ref.read(tableProgressProvider);
                        save(
                          current.copyWith(
                            forged: {...current.forged}..remove(card.id),
                          ),
                        );
                      }
                    },
                  ),
                ),
            ],
            const Divider(),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show rewards'),
              subtitle: const Text(
                'Show scores, chip animations and new card offers',
              ),
              value: progress.showRewards,
              onChanged: (v) => save(progress.copyWith(showRewards: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Table sounds'),
              subtitle: const Text('Paper, felt and chips'),
              value: progress.sound,
              onChanged: (v) {
                save(progress.copyWith(sound: v));
                if (v) playCue('chip');
              },
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: load, child: const Text('Import deck')),
        TextButton(
          onPressed: selected.isEmpty ? null : () => share(progress),
          child: Text('Export selected (${selected.length})'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Future<bool> confirm(String title) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => TableDialog(
          title: Text('Remove “$title”?'),
          content: const Text(
            'Existing copies in other hands and sessions will stay.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      ) ??
      false;
}
