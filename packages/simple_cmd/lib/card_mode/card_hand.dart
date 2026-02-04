import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'card_deck.dart';
import 'playing_card.dart';

/// A hand of cards displayed in a fan layout at the bottom of the screen
class CardHand extends StatefulWidget {
  final List<PromptCard> cards;
  final ValueChanged<PromptCard> onCardPlayed;
  final VoidCallback onDrawMore;
  final VoidCallback onShuffle;

  const CardHand({
    super.key,
    required this.cards,
    required this.onCardPlayed,
    required this.onDrawMore,
    required this.onShuffle,
  });

  @override
  State<CardHand> createState() => _CardHandState();
}

class _CardHandState extends State<CardHand> with TickerProviderStateMixin {
  int? _hoveredIndex;
  int? _selectedIndex;
  late List<AnimationController> _dealControllers;
  late List<Animation<double>> _dealAnimations;

  @override
  void initState() {
    super.initState();
    _initDealAnimations();
  }

  void _initDealAnimations() {
    _dealControllers = List.generate(
      widget.cards.length,
      (i) => AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 300 + i * 100),
      ),
    );

    _dealAnimations = _dealControllers.map((c) {
      return CurvedAnimation(parent: c, curve: Curves.elasticOut);
    }).toList();

    // Start deal animation
    for (int i = 0; i < _dealControllers.length; i++) {
      Future.delayed(Duration(milliseconds: i * 80), () {
        if (mounted) _dealControllers[i].forward();
      });
    }
  }

  @override
  void didUpdateWidget(CardHand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cards.length != widget.cards.length) {
      // Dispose old controllers
      for (final c in _dealControllers) {
        c.dispose();
      }
      _initDealAnimations();
    }
  }

  @override
  void dispose() {
    for (final c in _dealControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _playCard(int index) {
    setState(() => _selectedIndex = index);

    // Animate card flying up
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        widget.onCardPlayed(widget.cards[index]);
        setState(() => _selectedIndex = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cardCount = widget.cards.length;
    if (cardCount == 0) return const SizedBox.shrink();

    // Calculate fan parameters
    const fanAngle = 5.0; // Degrees between cards
    const hoverLift = 30.0;
    final totalAngle = (cardCount - 1) * fanAngle;
    final startAngle = -totalAngle / 2;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Action buttons
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ActionButton(
                icon: Icons.refresh_rounded,
                label: 'Shuffle',
                onTap: widget.onShuffle,
              ),
              const SizedBox(width: 16),
              _ActionButton(
                icon: Icons.add_card_rounded,
                label: 'Draw',
                onTap: widget.onDrawMore,
              ),
            ],
          ),
        ),

        // Card hand
        SizedBox(
          height: 220,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              for (int i = 0; i < cardCount; i++)
                AnimatedBuilder(
                  animation: _dealAnimations.length > i
                      ? _dealAnimations[i]
                      : const AlwaysStoppedAnimation(1.0),
                  builder: (context, child) {
                    final dealProgress = _dealAnimations.length > i
                        ? _dealAnimations[i].value
                        : 1.0;
                    final isHovered = _hoveredIndex == i;
                    final isSelected = _selectedIndex == i;
                    final angle = startAngle + i * fanAngle;

                    // Card offset based on position in hand
                    final xOffset = (i - (cardCount - 1) / 2) * 60;
                    final baseYOffset =
                        math.pow((i - (cardCount - 1) / 2).abs(), 2) * 3;
                    final hoverYOffset = isHovered ? -hoverLift : 0.0;
                    final selectYOffset = isSelected ? -100.0 : 0.0;

                    // Entry animation
                    final entryYOffset = (1 - dealProgress) * 200;
                    final entryRotation = (1 - dealProgress) * 30;
                    final entryScale = 0.5 + dealProgress * 0.5;

                    return Positioned(
                      bottom: 20,
                      child: Transform.translate(
                        offset: Offset(0, entryYOffset),
                        child: PlayingCard(
                          card: widget.cards[i],
                          isSelected: isSelected,
                          isHovered: isHovered,
                          rotation: (isHovered ? 0 : angle),
                          scale:
                              (isHovered ? 1.15 : 1.0) *
                              dealProgress *
                              (isSelected ? 1.2 : 1.0),
                          offset: Offset(
                            xOffset,
                            baseYOffset + hoverYOffset + selectYOffset,
                          ),
                          onHover: () => setState(() => _hoveredIndex = i),
                          onHoverExit: () =>
                              setState(() => _hoveredIndex = null),
                          onTap: () => _playCard(i),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),

        // Prompt preview on hover
        AnimatedOpacity(
          opacity: _hoveredIndex != null ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            child: _hoveredIndex != null
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      widget.cards[_hoveredIndex!].prompt,
                      style: GoogleFonts.firaCode(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
