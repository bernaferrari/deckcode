import 'package:deckcode/theme/deck_button.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/theme/deck_icons.dart';

import 'card_deck.dart';
import 'card_hand.dart';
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
  ValueChanged<PromptCard>? onDragOut,
}) {
  // Shown in the overlay rather than as a dialog route: pushing or popping
  // a route cancels every pointer in progress, and a card dragged out of
  // the deck has to keep going once the deck closes.
  final overlay = Overlay.of(context, rootOverlay: true);
  final gone = Completer<void>();
  final closing = ValueNotifier(false);
  void close() => closing.value = true;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _DeckLayer(
      closing: closing,
      onClose: close,
      onGone: () {
        entry.remove();
        closing.dispose();
        gone.complete();
      },
      child: _DeckBrowser(
        catalog: catalog,
        inHand: inHand,
        discarded: discarded,
        onPull: onPull,
        onForge: onForge,
        onDragOut: onDragOut,
        onClose: close,
      ),
    ),
  );
  overlay.insert(entry);
  return gone.future;
}

/// The deck's own modal layer: a dimmed backdrop that closes it, the panel
/// rising in, and Escape. Closing, it lets go of the pointer at once, so
/// whatever is under it (the table, mid-drag) takes over immediately.
class _DeckLayer extends StatefulWidget {
  final ValueNotifier<bool> closing;
  final VoidCallback onClose;
  final VoidCallback onGone;
  final Widget child;

  const _DeckLayer({
    required this.closing,
    required this.onClose,
    required this.onGone,
    required this.child,
  });

  @override
  State<_DeckLayer> createState() => _DeckLayerState();
}

class _DeckLayerState extends State<_DeckLayer>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 220),
  )..forward();

  @override
  void initState() {
    super.initState();
    widget.closing.addListener(_onClosing);
  }

  void _onClosing() {
    if (!widget.closing.value) return;
    setState(() {});
    _c.reverse().whenComplete(() {
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    widget.closing.removeListener(_onClosing);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final closing = widget.closing.value;
    return IgnorePointer(
      ignoring: closing,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
        },
        child: FocusScope(
          autofocus: true,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final a = _c.value;
              final t = Curves.easeOutCubic.transform(a);
              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: Semantics(
                      label: 'Close the deck',
                      button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onClose,
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.5 * a),
                        ),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: a,
                    child: Transform.translate(
                      offset: Offset(0, (1 - t) * 40),
                      child: Transform.scale(
                        scale: 0.94 + 0.06 * t,
                        alignment: Alignment.bottomLeft,
                        child: child,
                      ),
                    ),
                  ),
                ],
              );
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

enum _Filter { all, context, code, verify, craft, skills }

/// "19 cards · 13 in the pile": the same count the pile shows on the table.
String _countLine(List<PromptCard> catalog, Set<String> out) {
  final skills = catalog.where((c) => c.source == CardSource.skill).length;
  final cards = catalog.length - skills;
  final left = catalog
      .where((c) => c.source != CardSource.skill && !out.contains(c.id))
      .length;
  return [
    left == cards ? '$cards cards' : '$cards cards · $left in the pile',
    if (skills > 0) '$skills ${skills == 1 ? 'skill' : 'skills'}',
  ].join(' · ');
}

class _DeckBrowser extends StatefulWidget {
  final List<PromptCard> catalog;
  final Set<String> inHand;
  final Set<String> discarded;
  final ValueChanged<PromptCard> onPull;
  final ValueChanged<String> onForge;

  /// A card dragged out of the deck: it goes to the hand and the deck
  /// closes, so the drag can carry on to the table.
  final ValueChanged<PromptCard>? onDragOut;

  const _DeckBrowser({
    required this.catalog,
    required this.inHand,
    required this.discarded,
    required this.onPull,
    required this.onForge,
    this.onDragOut,
    required this.onClose,
  });

  /// Closes the deck.
  final VoidCallback onClose;

  @override
  State<_DeckBrowser> createState() => _DeckBrowserState();
}

class _DeckBrowserState extends State<_DeckBrowser> {
  final _search = TextEditingController();
  bool _picked = false;
  final _searchFocus = FocusNode();
  final _matches = ScrollController();
  static const _rowHeight = 64.0;
  int _index = 0;

  void _resetResults() {
    setState(() {
      _index = 0;
      _hovered = null;
    });
    if (_matches.hasClients) _matches.jumpTo(0);
  }

  _Filter _filter = _Filter.all;
  PromptCard? _hovered;

  @override
  void initState() {
    super.initState();
    _search.addListener(_resetResults);
  }

  @override
  void dispose() {
    _matches.dispose();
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
    if (words.isNotEmpty) {
      scored.sort((a, b) {
        final rank = b.$2.compareTo(a.$2);
        return rank != 0 ? rank : a.$1.title.compareTo(b.$1.title);
      });
    }
    return [for (final (c, _) in scored) c];
  }

  void _pull(PromptCard card) {
    if (_picked) return;
    _picked = true;
    HapticFeedback.mediumImpact();
    widget.onPull(card);
    widget.onClose();
  }

  void _dragOut(PromptCard card) {
    widget.onDragOut?.call(card);
    widget.onClose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !_search.value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final results = _results;
    if (_search.text.trim().isNotEmpty &&
        results.isNotEmpty &&
        (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.arrowUp)) {
      setState(
        () => _index = (_index + (key == LogicalKeyboardKey.arrowDown ? 1 : -1))
            .clamp(0, results.length - 1),
      );
      if (_matches.hasClients) {
        final pos = _matches.position;
        final top = _index * _rowHeight;
        final bottom = top + _rowHeight - pos.viewportDimension;
        _matches.jumpTo(
          pos.pixels
              .clamp(math.min(top, bottom), top)
              .clamp(0.0, pos.maxScrollExtent)
              .toDouble(),
        );
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent && results.isNotEmpty) {
        _pull(
          _search.text.trim().isEmpty
              ? _hovered ?? results.first
              : results[_index],
        );
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _list(List<PromptCard> results) => ListView.builder(
    controller: _matches,
    padding: const EdgeInsets.fromLTRB(22, 0, 18, 12),
    itemExtent: _rowHeight,
    itemCount: results.length,
    itemBuilder: (context, i) {
      final card = results[i];
      final selected = i == _index;
      return MouseRegion(
        onHover: (_) {
          if (!selected) setState(() => _index = i);
        },
        child: Semantics(
          selected: selected,
          child: ListTile(
            onTap: () => _pull(card),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            tileColor: selected
                ? CardVisuals.chalk.withValues(alpha: .1)
                : null,
            leading: SuitPip(
              suit: card.suit,
              size: 17,
              color: card.suit.isRed ? CardVisuals.alarm : CardVisuals.chalk,
            ),
            title: Text(
              card.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.sans(
                size: 15,
                color: CardVisuals.chalk,
                weight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              card.subtitle.replaceAll('\n', ' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.sans(size: 13, color: CardVisuals.chalkMuted),
            ),
            trailing: selected
                ? DeckIcon(DeckGlyph.enter, size: 18, color: CardVisuals.gold)
                : null,
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final results = _results;
    final query = _search.text.trim();
    final card = query.isNotEmpty
        ? results.elementAtOrNull(_index)
        : (results.contains(_hovered) ? _hovered : null);
    final width = math.min(1040.0, size.width - 64);
    // Wide enough for the grid and a reading pane beside it: the pane
    // takes the space five-card suits would leave empty.
    final reader = width >= 860;

    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: width,
          height: math.min(720, size.height - 64),
          decoration: BoxDecoration(
            color: CardVisuals.panel,
            borderRadius: BorderRadius.circular(CardVisuals.dialogRadius),
            border: Border.all(color: CardVisuals.panelEdge),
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
                Color.lerp(CardVisuals.panel, Colors.white, 0.05)!,
                CardVisuals.panel,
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
                        _countLine(widget.catalog, {
                          ...widget.inHand,
                          ...widget.discarded,
                        }),
                        style: AppType.sans(
                          size: 12,
                          color: CardVisuals.chalkFaint,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TableCloseButton(onTap: () => widget.onClose()),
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
                        onTap: () {
                          _filter = f;
                          _resetResults();
                          _searchFocus.requestFocus();
                        },
                      ),
                      const SizedBox(width: 4),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _body(results, query)),
                    if (reader && results.isNotEmpty)
                      _Reader(
                        card: card,
                        query: query,
                        hasResults: results.isNotEmpty,
                        inHand: card != null && widget.inHand.contains(card.id),
                        discarded:
                            card != null && widget.discarded.contains(card.id),
                      ),
                  ],
                ),
              ),
              if (!reader)
                _Footer(
                  card: card,
                  query: query,
                  hasResults: results.isNotEmpty,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(List<PromptCard> results, String query) => results.isEmpty
      ? _Empty(
          query: query,
          filtered: _filter != _Filter.all,
          onForge: () {
            if (_filter != _Filter.all) {
              _filter = _Filter.all;
              _resetResults();
              _searchFocus.requestFocus();
              return;
            }
            widget.onClose();
            widget.onForge(query);
          },
        )
      : query.isNotEmpty
      ? Material(type: MaterialType.transparency, child: _list(results))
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
          onDragOut: widget.onDragOut == null ? null : _dragOut,
          // Sticky: the pane keeps the last card read rather
          // than blanking between cards.
          onHover: (c) {
            if (c != null) setState(() => _hovered = c);
          },
        );
}

class _Grid extends StatelessWidget {
  final List<PromptCard> cards;
  final bool grouped;
  final Set<String> inHand;
  final Set<String> discarded;
  final ValueChanged<PromptCard> onPull;
  final ValueChanged<PromptCard>? onDragOut;
  final ValueChanged<PromptCard?> onHover;
  final List<String> query;

  const _Grid({
    this.query = const [],
    required this.cards,
    required this.grouped,
    required this.inHand,
    required this.discarded,
    required this.onPull,
    this.onDragOut,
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
          onDragOut: onDragOut == null ? null : () => onDragOut!(c),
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
  final VoidCallback? onDragOut;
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
    this.onDragOut,
    required this.onHover,
    this.query = const [],
  });

  @override
  State<_DeckCard> createState() => _DeckCardState();
}

class _DeckCardState extends State<_DeckCard> {
  bool _hovered = false;
  final _cardKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    // Where the card is now, said under it rather than stamped on its face.
    final status = widget.inHand
        ? 'In your hand'
        : widget.discarded
        ? 'Out till reshuffle'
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
        child: DeckButton(
          label: widget.card.title,
          onFocusChange: (focused) {
            if (focused) widget.onHover(true);
          },
          onTap: () {
            // Where the card sits, so it can fly from here to the table.
            final box = _cardKey.currentContext?.findRenderObject();
            if (box is RenderBox && box.attached) {
              CardAnchors.launchFrom(
                widget.card.id,
                box.localToGlobal(Offset.zero) & box.size,
              );
            }
            widget.onTap();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSlide(
                offset: Offset(0, _hovered ? -0.04 : 0),
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: widget.discarded && !_hovered ? 0.4 : 1,
                  duration: const Duration(milliseconds: 160),
                  child: Container(
                    key: _cardKey,
                    foregroundDecoration: widget.inHand
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              CardVisuals.cardRadius,
                            ),
                            border: Border.all(
                              color: CardVisuals.gold,
                              width: 1.5,
                            ),
                          )
                        : null,
                    // Drag it out like any card in the hand: the deck gets
                    // out of the way and the table takes it.
                    child: TableDraggable(
                      data: CardDrag(widget.card.id),
                      enabled: widget.onDragOut != null,
                      ghost: false,
                      feedback: PlayingCard(card: widget.card, compact: true),
                      onDragStarted: widget.onDragOut,
                      // The face ignores the pointer; this box takes the
                      // press so the drag can start.
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          color: Colors.transparent,
                        ),
                        child: IgnorePointer(
                          child: PlayingCard(
                            card: widget.card,
                            compact: true,
                            showRole: false,
                            isHovered: _hovered,
                            highlight: widget.query,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 14,
                child: status == null
                    ? null
                    : Text(
                        status,
                        style: AppType.sans(
                          size: 10.5,
                          weight: widget.inHand
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: widget.inHand
                              ? CardVisuals.gold
                              : CardVisuals.chalkFaint,
                        ),
                      ),
              ),
            ],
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
          const DeckIcon(
            DeckGlyph.search,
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
                hintText: 'Search the deck',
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
                child: DeckIcon(
                  DeckGlyph.close,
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
  bool _pressed = false;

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
    // Shape says state: the picked filter rounds into a full pill, the rest
    // stay squarer, and the corners spring between the two. Pressing pinches
    // them in a little first.
    final radius = _pressed ? 6.0 : (on ? 16.0 : 8.0);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DeckButton(
        selected: widget.selected,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          setState(() => _pressed = false);
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: radius),
          duration: Duration(milliseconds: _pressed ? 90 : 420),
          curve: _pressed ? Curves.easeOut : Curves.elasticOut,
          builder: (context, r, child) => AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            height: 32,
            padding: EdgeInsets.symmetric(horizontal: on ? 14 : 11),
            decoration: BoxDecoration(
              color: on
                  ? CardVisuals.stock
                  : CardVisuals.chalk.withValues(alpha: _hovered ? 0.08 : 0.03),
              borderRadius: BorderRadius.circular(r.clamp(0.0, 16.0)),
              border: Border.all(
                color: on
                    ? CardVisuals.stock
                    : CardVisuals.chalk.withValues(alpha: 0.12),
              ),
            ),
            alignment: Alignment.center,
            child: child,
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
                DeckIcon(DeckGlyph.sparkle, size: 12, color: fg),
                const SizedBox(width: 5),
              ],
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 160),
                style: AppType.sans(
                  size: 12,
                  weight: on ? FontWeight.w600 : FontWeight.w400,
                  color: fg,
                ),
                child: Text(label),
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
      height: card == null ? 48 : 64,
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
          _DeckShortcuts(query: query, hasResults: hasResults),
        ],
      ),
    );
  }
}

class _DeckShortcuts extends StatelessWidget {
  final String query;
  final bool hasResults;
  const _DeckShortcuts({required this.query, required this.hasResults});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        if (query.isNotEmpty && hasResults)
          const _Hint(keys: '↑ ↓', label: 'choose'),
        if (query.isNotEmpty && hasResults)
          const _Hint(keys: '⏎', label: 'add card'),
        const _Hint(keys: 'esc', label: 'close'),
      ],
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
  final bool filtered;
  const _Empty({
    required this.query,
    required this.onForge,
    required this.filtered,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            filtered ? 'No matches with this filter.' : 'No matching cards.',
            textAlign: TextAlign.center,
            style: AppType.serif(
              size: 17,
              italic: true,
              color: CardVisuals.chalkMuted,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onForge,
            icon: DeckIcon(
              filtered ? DeckGlyph.search : DeckGlyph.plus,
              size: 16,
            ),
            label: Text(
              filtered ? 'Search all cards' : 'Create a card',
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

/// The card under the pointer, read in full: what it is, where it sits,
/// and the whole prompt it hands the agent.
class _Reader extends StatelessWidget {
  final PromptCard? card;
  final bool inHand;
  final bool discarded;
  final String query;
  final bool hasResults;
  const _Reader({
    required this.query,
    required this.hasResults,
    required this.card,
    required this.inHand,
    required this.discarded,
  });

  static const width = 292.0;

  @override
  Widget build(BuildContext context) {
    final card = this.card;
    return Container(
      width: width,
      margin: const EdgeInsets.fromLTRB(0, 14, 20, 20),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
        border: Border.all(color: CardVisuals.panelEdge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: card == null ? const _ReaderEmpty() : _content(card)),
          Divider(color: CardVisuals.rule, height: 24),
          if (hasResults) ...[
            Text(
              query.isEmpty
                  ? 'Click to select · drag onto the table'
                  : 'Select a card to add it without sending.',
              style: AppType.sans(size: 11.5, color: CardVisuals.chalkFaint),
            ),
            const SizedBox(height: 6),
          ],
          _DeckShortcuts(query: query, hasResults: hasResults),
        ],
      ),
    );
  }

  Widget _content(PromptCard card) {
    final skill = card.source == CardSource.skill;
    final red = card.suit == CardSuit.diamonds || card.suit == CardSuit.hearts;
    final status = inHand
        ? 'In your hand'
        : discarded
        ? 'Discarded'
        : 'In the deck';
    return Column(
      key: ValueKey(card.id),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (card.suit != CardSuit.special) ...[
              SuitPip(
                suit: card.suit,
                size: 11,
                color: red ? CardVisuals.alarm : CardVisuals.chalk,
              ),
              const SizedBox(width: 7),
            ],
            Text(
              (skill ? 'Skill' : CardVisuals.suitRole(card.suit)).toUpperCase(),
              style: AppType.sans(
                size: 10,
                weight: FontWeight.w700,
                letterSpacing: 1.5,
                color: CardVisuals.chalkMuted,
              ),
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          card.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.serif(
            size: 21,
            weight: FontWeight.w600,
            color: CardVisuals.chalk,
            height: 1.15,
          ),
        ),
        if (card.subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            card.subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.sans(size: 12.5, color: CardVisuals.chalkMuted),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          status,
          style: AppType.sans(
            size: 11.5,
            weight: inHand ? FontWeight.w600 : FontWeight.w400,
            color: inHand ? CardVisuals.gold : CardVisuals.chalkFaint,
          ),
        ),
        const SizedBox(height: 14),
        Container(height: 1, color: CardVisuals.rule),
        const SizedBox(height: 12),
        Text(
          'PROMPT',
          style: AppType.sans(
            size: 9.5,
            weight: FontWeight.w700,
            letterSpacing: 1.4,
            color: CardVisuals.chalkFaint,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ShaderMask(
            // Fade the last lines rather than cutting a sentence in half.
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.85, 1],
              colors: [Colors.white, Colors.transparent],
            ).createShader(r),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: SelectableText(
                card.prompt.trim(),
                style: AppType.mono(
                  size: 11.5,
                  color: CardVisuals.chalk.withValues(alpha: 0.8),
                  height: 1.55,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReaderEmpty extends StatelessWidget {
  const _ReaderEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: -0.08,
            child: Container(
              width: 58,
              height: 82,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(CardVisuals.cardRadius),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(painter: CardBackPainter()),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Hover a card to see its prompt',
            style: AppType.serif(
              size: 16,
              weight: FontWeight.w600,
              color: CardVisuals.chalkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
