import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/collection.dart';
import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/card_mode/table_progress.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/settings/updates.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('the downloadable starter deck imports without custom instructions', () {
    final hands = DeckFile.read(
      File('../../docs/starter.deck.json').readAsStringSync(),
    );
    expect(hands, hasLength(3));
    expect(
      hands.values
          .expand((cards) => cards)
          .every((card) => card.source == CardSource.deck),
      isTrue,
    );
  });
  final fox = PromptCard.custom(
    title: 'Look again',
    prompt: 'Check the boundaries',
    emoji: '🦊',
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'deck exports only selected cards and never overwrites local identities',
    () {
      final original = TableProgress(
        savedHands: {
          'Review': [fox, fullDeck.first],
        },
        favorites: {'Review'},
        sound: true,
        suggestRules: false,
        projectDecks: {'/private': 'bug'},
        forged: {fox.id: fox},
      );
      final copy = TableProgress.fromJson(original.toJson());
      expect(copy.forged.values.single.emoji, '🦊');
      expect(copy.favorites, {'Review'});
      expect(copy.sound, isTrue);
      expect(copy.suggestRules, isFalse);
      expect(TableProgress.fromJson({}).suggestRules, isTrue);
      expect(
        TableProgress.fromJson({'showRewards': false}).suggestRules,
        isFalse,
      );
      final text = utf8.decode(DeckFile.encode(original.savedHands));
      expect(text, isNot(contains('/private')));
      final added = DeckFile.merge(original, DeckFile.read(text));
      expect(added.savedHands.keys, ['Review', 'Review (2)']);
      expect(added.savedHands['Review (2)']!.first.id, isNot(fox.id));
      expect(added.savedHands['Review (2)']!.last, fullDeck.first);
      expect(added.forged.length, 2);
    },
  );
  test('a malformed or partial deck fails as a whole', () {
    for (final cards in [
      ['missing'],
      [fullDeck.first.id, fullDeck.first.id],
      [],
      [
        {'id': 'clubs_diff', 'prompt': 'surprise'},
      ],
    ]) {
      expect(
        () => DeckFile.read(
          jsonEncode({
            'format': 'deckcode/1',
            'hands': {
              'A': [fullDeck.first.id],
              'B': cards,
            },
          }),
        ),
        throwsFormatException,
      );
    }
  });
  test('repeated requests offer a card once and ignore card plays', () {
    UserMessage ask({PlayedHand? hand}) => UserMessage(
      id: 'a',
      timestamp: DateTime.now(),
      text: fox.prompt,
      hand: hand,
    );
    expect(repeatSuggestion([ask(), ask()], []), fox.prompt);
    expect(repeatSuggestion([ask(), ask()], [fox]), isNull);
    expect(
      repeatSuggestion([ask(), ask(hand: const PlayedHand(name: 'A'))], []),
      isNull,
    );
  });
  test(
    'starter decks follow the project and forged cards persist in the catalog',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(cardTableProvider, (_, _) {});
      final terminal = container.read(terminalProvider.notifier);
      final folder = Directory.systemTemp.createTempSync();
      addTearDown(() => folder.deleteSync(recursive: true));
      await terminal.createSession('First', workingDirectory: folder.path);
      final table = container.read(cardTableControllerProvider);
      await table.reload();
      table.selectDeck(starterDecks.last.id);
      table.forgeCustomCard(
        title: 'Mine',
        prompt: 'Explain this change.',
        suit: CardSuit.hearts,
        emoji: '🦊',
      );
      await terminal.createSession(
        'Other',
        workingDirectory: Directory.systemTemp.path,
      );
      await container.read(cardTableControllerProvider).reload();
      expect(
        container.read(cardTableProvider).activeDeckId,
        starterDecks.first.id,
      );
      await terminal.createSession('Return', workingDirectory: folder.path);
      final next = container.read(cardTableControllerProvider);
      await next.reload();
      expect(
        container.read(cardTableProvider).activeDeckId,
        starterDecks.last.id,
      );
      expect(next.catalog.any((c) => c.title == 'Mine'), isTrue);
    },
  );
  test('dealer distinguishes a changed declaration from unchanged context', () {
    expect(
      RepoRadar.touchesApi('@@ test\n class Old {}\n+// changed'),
      isFalse,
    );
    expect(RepoRadar.touchesApi('+export function total() {'), isTrue);
    final cards = Dealer.repoCards(
      const RepoSnapshot(
        isGitRepo: true,
        changedFileCount: 13,
        apiChanged: true,
        changedFiles: ['src/auth/login.ts'],
      ),
    );
    expect(cards.take(3).map((e) => e.id), [
      'repo_auth',
      'repo_api',
      'repo_commits',
    ]);
  });
  test(
    'release detection handles numeric versions and refuses missing integrity data',
    () async {
      final bytes = utf8.encode('example');
      final metadata = {
        'tag_name': 'v1.10.0',
        'assets': [
          {
            'name': 'Deckcode.dmg',
            'digest': 'sha256:${sha256.convert(bytes)}',
            'size': bytes.length,
          },
        ],
      };
      expect(UpdateRelease.newer(metadata, '1.11.0'), isNull);
      expect(UpdateRelease.newer(metadata, '1.10.0'), isNull);
      final update = UpdateRelease.newer(metadata, '1.9.0')!;
      final folder = Directory.systemTemp.createTempSync();
      addTearDown(() => folder.deleteSync(recursive: true));
      final file = File('${folder.path}/image')..writeAsBytesSync(bytes);
      expect(await update.matches(file), isTrue);
      file.writeAsStringSync('changed');
      expect(await update.matches(file), isFalse);
      expect(
        () => UpdateRelease.newer({
          ...metadata,
          'assets': [
            {'name': 'Deckcode.dmg', 'size': 5, 'digest': 'bad'},
          ],
        }, '1.0.0'),
        throwsFormatException,
      );
    },
  );
  testWidgets(
    'collection opens at minimum size, favorites a hand and restores it without running',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(cardTableProvider, (_, _) {});
      final table = container.read(cardTableControllerProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: CollectionBook())),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Suggest house rules'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suggest house rules'));
      await tester.pumpAndSettle();
      expect(container.read(cardTableProvider).progress.suggestRules, isFalse);
      table.saveHand('First hand', [fullDeck.first]);
      await tester.pump();
      await tester.ensureVisible(find.byTooltip('Favorite'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Favorite'));
      await tester.pump();
      expect(container.read(tableProgressProvider).favorites, {'First hand'});
      await tester.tap(find.text('First hand'));
      await tester.pump();
      expect(container.read(cardTableProvider).selectedCards, [fullDeck.first]);
      expect(container.read(cardTableProvider).isExecuting, isFalse);
    },
  );
}
