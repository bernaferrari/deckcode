import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_cmd/theme/app_type.dart';

import 'card_deck.dart';
import 'card_visuals.dart';
import 'playing_card.dart';

/// Opens the whole deck spread out on the felt. Picking a card pulls it into
/// the hand.
Future<void> showDeckBrowser(
  BuildContext context, {
  required List<PromptCard> catalog,
  required Set<String> inHand,
  required Set<String> discarded,
  required ValueChanged<PromptCard> onPull,
  required ValueChanged<String> onForge,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close the deck',
    barrierColor: Colors.black.withValues(alpha: 0.5),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (context, _, _) => _DeckBrowser(
      catalog: catalog,
      inHand: inHand,
      discarded: discarded,
      onPull: onPull,
      onForge: onForge,
    ),
    transitionBuilder: (context, a, _, child) {
      final t = Curves.easeOutCubic.transform(a.value);
      return Opacity(
        opacity: a.value,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 40),
          child: Transform.scale(
            scale: 0.94 + 0.06 * t,
            alignment: Alignment.bottomLeft,
            child: child,
          ),
        ),
      );
    },
  );
}

enum _Filter { all, context, code, verify, craft, skills }

String _countLine(List<PromptCard> catalog) {
  final skills = catalog.where((c) => c.source == CardSource.skill).length;
  final cards = catalog.length - skills;
  return [
    '$cards cards',
    if (skills > 0) '$skills ${skills == 1 ? 'skill' : 'skills'}',
  ].join(' and ');
}

class _DeckBrowser extends StatefulWidget {
  final List<PromptCard> catalog;
  final Set<String> inHand;
  final Set<String> discarded;
  final ValueChanged<PromptCard> onPull;
  final ValueChanged<String> onForge;

  const _DeckBrowser({
    required this.catalog,
    required this.inHand,
    required this.discarded,
    required this.onPull,
    required this.onForge,
  });

  @override
  State<_DeckBrowser> createState() => _DeckBrowserState();
}

class _DeckBrowserState extends State<_DeckBrowser> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  _Filter _filter = _Filter.all;
  PromptCard? _hovered;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool _passes(PromptCard c) => switch (_filter) {
    _Filter.all => true,
    _Filter.context => c.suit == CardSuit.clubs,
    _Filter.code => c.suit == CardSuit.spades,
    _Filter.verify => c.suit == CardSuit.diamonds,
    _Filter.craft => c.suit == CardSuit.hearts,
    _Filter.skills => c.source == CardSource.skill,
  };

  /// Higher is a better match: title first, then subtitle, then prompt.
  int _score(PromptCard c, List<String> words) {
    if (words.isEmpty) return 1;
    final title = c.title.toLowerCase();
    final sub = c.subtitle.toLowerCase();
    final prompt = c.prompt.toLowerCase();
    final role = CardVisuals.suitRole(c.suit).toLowerCase();
    var score = 0;
    for (final w in words) {
      if (title.startsWith(w)) {
        score += 6;
      } else if (title.contains(w)) {
        score += 4;
      } else if (sub.contains(w) || role.contains(w)) {
        score += 2;
      } else if (prompt.contains(w)) {
        score += 1;
      } else {
        return 0;
      }
    }
    return score;
  }

  List<PromptCard> get _results {
    final words = _search.text
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final scored = [
      for (final c in widget.catalog)
        if (_passes(c))
          if (_score(c, words) case final s when s > 0) (c, s),
    ];
    if (words.isNotEmpty) scored.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (c, _) in scored) c];
  }

  void _pull(PromptCard card) {
    HapticFeedback.mediumImpact();
    widget.onPull(card);
    Navigator.of(context).pop();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      final results = _results;
      if (results.isNotEmpty) {
        _pull(results.first);
      } else if (_search.text.trim().isNotEmpty) {
        Navigator.of(context).pop();
        widget.onForge(_search.text.trim());
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final results = _results;
    final query = _search.text.trim();

    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: math.min(1040, size.width - 64),
          height: math.min(720, size.height - 64),
          decoration: BoxDecoration(
            color: CardVisuals.feltDeep,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: CardVisuals.chalk.withValues(alpha: 0.12),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 60,
                offset: const Offset(0, 24),
              ),
            ],
            gradient: RadialGradient(
              center: const Alignment(0, -0.6),
              radius: 1.2,
              colors: [
                Color.lerp(CardVisuals.feltDeep, Colors.white, 0.05)!,
                CardVisuals.feltDeep,
              ],
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 24, 20, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'The deck',
                      style: AppType.serif(
                        size: 24,
                        weight: FontWeight.w600,
                        color: CardVisuals.chalk,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${_countLine(widget.catalog)}  ·  pick one to play it',
                        style: AppType.sans(
                          size: 12,
                          color: CardVisuals.chalkFaint,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _CloseButton(onTap: () => Navigator.of(context).pop()),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 16, 28, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Focus(
                        onKeyEvent: _onKey,
                        child: _SearchField(
                          controller: _search,
                          focusNode: _searchFocus,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    for (final f in _Filter.values) ...[
                      _FilterChip(
                        filter: f,
                        selected: _filter == f,
                        onTap: () => setState(() => _filter = f),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: results.isEmpty
                    ? _Empty(
                        query: query,
                        onForge: () {
                          Navigator.of(context).pop();
                          widget.onForge(query);
                        },
                      )
                    : _Grid(
                        query: _search.text
                            .toLowerCase()
                            .split(RegExp(r'\s+'))
                            .where((w) => w.isNotEmpty)
                            .toList(),
                        cards: results,
                        grouped: query.isEmpty && _filter == _Filter.all,
                        inHand: widget.inHand,
                        discarded: widget.discarded,
                        onPull: _pull,
                        onHover: (c) => setState(() => _hovered = c),
                      ),
              ),
              _Footer(
                card: _hovered,
                query: query,
                hasResults: results.isNotEmpty,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final List<PromptCard> cards;
  final bool grouped;
  final Set<String> inHand;
  final Set<String> discarded;
  final ValueChanged<PromptCard> onPull;
  final ValueChanged<PromptCard?> onHover;
  final List<String> query;

  const _Grid({
    this.query = const [],
    required this.cards,
    required this.grouped,
    required this.inHand,
    required this.discarded,
    required this.onPull,
    required this.onHover,
  });

  static const _order = [
    CardSuit.clubs,
    CardSuit.spades,
    CardSuit.diamonds,
    CardSuit.hearts,
    CardSuit.special,
  ];

  Widget _wrap(List<PromptCard> list, {int startIndex = 0}) => Wrap(
    spacing: 14,
    runSpacing: 18,
    children: [
      for (final (i, c) in list.indexed)
        _DeckCard(
          key: ValueKey(c.id),
          card: c,
          index: startIndex + i,
          inHand: inHand.contains(c.id),
          discarded: discarded.contains(c.id),
          onTap: () => onPull(c),
          onHover: (h) => onHover(h ? c : null),
          query: query,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    if (grouped) {
      var index = 0;
      for (final suit in _order) {
        final group = cards.where((c) => c.suit == suit).toList();
        if (group.isEmpty) continue;
        children
          ..add(_SectionLabel(suit: suit, count: group.length))
          ..add(_wrap(group, startIndex: index))
          ..add(const SizedBox(height: 22));
        index += group.length;
      }
    } else {
      children.add(_wrap(cards));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 20),
      children: children,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final CardSuit suit;
  final int count;
  const _SectionLabel({required this.suit, required this.count});

  @override
  Widget build(BuildContext context) {
    final label = suit == CardSuit.special
        ? 'Skills & wildcards'
        : CardVisuals.suitRole(suit);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          if (suit != CardSuit.special) ...[
            SuitPip(
              suit: suit,
              size: 12,
              color: suit == CardSuit.diamonds || suit == CardSuit.hearts
                  ? CardVisuals.alarm
                  : CardVisuals.chalk,
            ),
            const SizedBox(width: 8),
          ],
          Text(
            label.toUpperCase(),
            style: AppType.sans(
              size: 10.5,
              weight: FontWeight.w700,
              letterSpacing: 1.6,
              color: CardVisuals.chalkMuted,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: AppType.mono(size: 10.5, color: CardVisuals.chalkFaint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 1,
              color: CardVisuals.chalk.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }
}

/// One card in the spread. It deals in with a small stagger and lifts when
/// hovered.
class _DeckCard extends StatefulWidget {
  final PromptCard card;
  final int index;
  final bool inHand;
  final bool discarded;
  final VoidCallback onTap;
  final ValueChanged<bool> onHover;

  /// The search words, marked in the card's title.
  final List<String> query;

  const _DeckCard({
    super.key,
    required this.card,
    required this.index,
    required this.inHand,
    required this.discarded,
    required this.onTap,
    required this.onHover,
    this.query = const [],
  });

  @override
  State<_DeckCard> createState() => _DeckCardState();
}

class _DeckCardState extends State<_DeckCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tag = widget.inHand
        ? 'In hand'
        : widget.discarded
        ? 'Discarded'
        : null;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + math.min(widget.index, 18) * 22),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) {
        final local = ((v - 0.3) / 0.7).clamp(0.0, 1.0);
        return Opacity(
          opacity: local,
          child: Transform.translate(
            offset: Offset(0, (1 - local) * 18),
            child: child,
          ),
        );
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          setState(() => _hovered = true);
          widget.onHover(true);
        },
        onExit: (_) {
          setState(() => _hovered = false);
          widget.onHover(false);
        },
        // Opaque: the card face inside ignores the pointer, so the tile
        // itself must take the tap.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedSlide(
            offset: Offset(0, _hovered ? -0.05 : 0),
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedOpacity(
                  opacity: widget.inHand && !_hovered ? 0.55 : 1,
                  duration: const Duration(milliseconds: 160),
                  child: IgnorePointer(
                    child: PlayingCard(
                      card: widget.card,
                      compact: true,
                      isHovered: _hovered,
                      highlight: widget.query,
                    ),
                  ),
                ),
                if (tag != null)
                  Positioned(
                    top: -8,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: widget.inHand
                              ? CardVisuals.gold
                              : CardVisuals.feltDeep,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: widget.inHand
                                ? CardVisuals.gold
                                : CardVisuals.chalk.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          tag,
                          style: AppType.sans(
                            size: 9.5,
                            weight: FontWeight.w600,
                            color: widget.inHand
                                ? CardVisuals.inkBlack
                                : CardVisuals.chalkMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  const _SearchField({required this.controller, required this.focusNode});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: CardVisuals.stock,
        borderRadius: BorderRadius.circular(10),
        boxShadow: CardVisuals.cardShadow(),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            size: 18,
            color: CardVisuals.inkMutedOnStock,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              cursorColor: CardVisuals.inkBlack,
              style: AppType.sans(size: 14, color: CardVisuals.inkBlack),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Search cards: tests, review, diff, refactor…',
                hintStyle: AppType.sans(
                  size: 14,
                  color: CardVisuals.inkMutedOnStock.withValues(alpha: 0.8),
                ),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: controller.clear,
              child: const MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: CardVisuals.inkMutedOnStock,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatefulWidget {
  final _Filter filter;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({
    required this.filter,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_FilterChip> createState() => _FilterChipState();
}

class _FilterChipState extends State<_FilterChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final (String label, CardSuit? suit) = switch (widget.filter) {
      _Filter.all => ('All', null),
      _Filter.context => ('Context', CardSuit.clubs),
      _Filter.code => ('Code', CardSuit.spades),
      _Filter.verify => ('Verify', CardSuit.diamonds),
      _Filter.craft => ('Craft', CardSuit.hearts),
      _Filter.skills => ('Skills', null),
    };
    final on = widget.selected;
    final fg = on ? CardVisuals.inkBlack : CardVisuals.chalkMuted;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: on
                ? CardVisuals.stock
                : CardVisuals.chalk.withValues(alpha: _hovered ? 0.08 : 0.03),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: on
                  ? CardVisuals.stock
                  : CardVisuals.chalk.withValues(alpha: 0.12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (suit != null) ...[
                SuitPip(
                  suit: suit,
                  size: 10,
                  color: on
                      ? CardVisuals.ink(suit)
                      : (suit == CardSuit.diamonds || suit == CardSuit.hearts
                            ? CardVisuals.alarm
                            : CardVisuals.chalkMuted),
                ),
                const SizedBox(width: 5),
              ] else if (widget.filter == _Filter.skills) ...[
                Icon(Icons.auto_awesome_rounded, size: 12, color: fg),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: AppType.sans(
                  size: 12,
                  weight: on ? FontWeight.w600 : FontWeight.w400,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final PromptCard? card;
  final String query;
  final bool hasResults;
  const _Footer({
    required this.card,
    required this.query,
    required this.hasResults,
  });

  @override
  Widget build(BuildContext context) {
    final card = this.card;
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.12),
        border: Border(
          top: BorderSide(color: CardVisuals.chalk.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            // Swapped instantly: hovering across cards changes it faster
            // than any crossfade could finish.
            child: Align(
              alignment: Alignment.centerLeft,
              child: card == null
                  ? Text(
                      key: const ValueKey('hint'),
                      'Hover a card to read what it tells the agent',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.sans(
                        size: 11.5,
                        color: CardVisuals.chalkFaint,
                      ),
                    )
                  : SizedBox(
                      key: ValueKey(card.id),
                      width: double.infinity,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: card.title,
                                  style: AppType.sans(
                                    size: 12.5,
                                    weight: FontWeight.w600,
                                    color: CardVisuals.chalk,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      '   ${card.source == CardSource.skill ? 'SKILL' : CardVisuals.suitRole(card.suit).toUpperCase()}',
                                  style: AppType.sans(
                                    size: 9.5,
                                    weight: FontWeight.w600,
                                    letterSpacing: 1.2,
                                    color: CardVisuals.chalkFaint,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            card.prompt.replaceAll(RegExp(r'\s+'), ' ').trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.mono(
                              size: 11,
                              color: CardVisuals.chalkMuted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 20),
          if (query.isNotEmpty) ...[
            _Hint(
              keys: '⏎',
              label: hasResults ? 'pull the top card' : 'forge it',
            ),
            const SizedBox(width: 14),
          ],
          const _Hint(keys: 'esc', label: 'close'),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final String keys;
  final String label;
  const _Hint({required this.keys, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        KeyCaps(
          keys,
          size: 15,
          color: CardVisuals.chalk.withValues(alpha: 0.45),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppType.sans(size: 11.5, color: CardVisuals.chalkFaint),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  final String query;
  final VoidCallback onForge;
  const _Empty({required this.query, required this.onForge});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'No card says “$query” yet.',
            style: AppType.serif(
              size: 17,
              italic: true,
              color: CardVisuals.chalkMuted,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onForge,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(
              'Forge “$query”',
              style: AppType.sans(size: 13, weight: FontWeight.w600),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: CardVisuals.stock,
              foregroundColor: CardVisuals.inkBlack,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CloseButton extends StatefulWidget {
  final VoidCallback onTap;
  const _CloseButton({required this.onTap});

  @override
  State<_CloseButton> createState() => _CloseButtonState();
}

class _CloseButtonState extends State<_CloseButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: CardVisuals.chalk.withValues(alpha: _hovered ? 0.1 : 0),
          ),
          child: Icon(
            Icons.close_rounded,
            size: 18,
            color: _hovered ? CardVisuals.chalk : CardVisuals.chalkFaint,
          ),
        ),
      ),
    );
  }
}
