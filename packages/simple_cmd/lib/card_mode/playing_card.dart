import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'card_deck.dart';

/// A single playing card widget with Balatro-style aesthetics
class PlayingCard extends StatefulWidget {
  final PromptCard card;
  final bool isSelected;
  final bool isHovered;
  final VoidCallback? onTap;
  final VoidCallback? onHover;
  final VoidCallback? onHoverExit;
  final double scale;
  final double rotation;
  final Offset offset;

  const PlayingCard({
    super.key,
    required this.card,
    this.isSelected = false,
    this.isHovered = false,
    this.onTap,
    this.onHover,
    this.onHoverExit,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.offset = Offset.zero,
  });

  @override
  State<PlayingCard> createState() => _PlayingCardState();
}

class _PlayingCardState extends State<PlayingCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final suit = widget.card.suit;
    final isRed = suit.isRed;
    final suitColor = isRed ? const Color(0xFFE53935) : const Color(0xFF1E1E2E);

    return MouseRegion(
      onEnter: (_) => widget.onHover?.call(),
      onExit: (_) => widget.onHoverExit?.call(),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _shimmerController,
          builder: (context, child) {
            return Transform.translate(
              offset: widget.offset,
              child: Transform.rotate(
                angle: widget.rotation * (math.pi / 180),
                child: Transform.scale(
                  scale: widget.scale,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 120,
                    height: 170,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBF0), // Cream paper color
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: widget.isSelected
                            ? const Color(0xFFFFD700)
                            : widget.isHovered
                            ? suitColor.withAlpha(180)
                            : const Color(0xFFD4C5A9),
                        width: widget.isSelected ? 3 : 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: widget.isHovered
                              ? suitColor.withAlpha(60)
                              : Colors.black.withAlpha(40),
                          blurRadius: widget.isHovered ? 20 : 10,
                          offset: Offset(0, widget.isHovered ? 10 : 5),
                        ),
                        if (widget.isSelected)
                          BoxShadow(
                            color: const Color(0xFFFFD700).withAlpha(100),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Stack(
                        children: [
                          // Subtle texture overlay
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _CardTexturePainter(
                                _shimmerController.value,
                                widget.isHovered,
                              ),
                            ),
                          ),
                          // Card content
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Top left rank + suit
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      widget.card.rank.symbol,
                                      style: GoogleFonts.righteous(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: suitColor,
                                        height: 1,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      suit.symbol,
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: suitColor,
                                        height: 1,
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                // Center emoji
                                Center(
                                  child: Text(
                                    widget.card.emoji,
                                    style: const TextStyle(fontSize: 32),
                                  ),
                                ),
                                const Spacer(),
                                // Card title
                                Center(
                                  child: Text(
                                    widget.card.title,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF2D2D2D),
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                // Suit category badge
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: suitColor.withAlpha(20),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      suit.name,
                                      style: GoogleFonts.inter(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w500,
                                        color: suitColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Bottom right rank (inverted)
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Transform.rotate(
                              angle: math.pi,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    widget.card.rank.symbol,
                                    style: GoogleFonts.righteous(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: suitColor.withAlpha(100),
                                      height: 1,
                                    ),
                                  ),
                                  Text(
                                    suit.symbol,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: suitColor.withAlpha(100),
                                      height: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Custom painter for subtle card texture and shimmer
class _CardTexturePainter extends CustomPainter {
  final double shimmerValue;
  final bool isHovered;

  _CardTexturePainter(this.shimmerValue, this.isHovered);

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle diagonal lines for paper texture
    final paint = Paint()
      ..color = const Color(0xFFE8E0D0).withAlpha(30)
      ..strokeWidth = 0.5;

    for (double i = -size.height; i < size.width + size.height; i += 8) {
      canvas.drawLine(
        Offset(i, 0),
        Offset(i + size.height, size.height),
        paint,
      );
    }

    // Shimmer effect when hovered
    if (isHovered) {
      final shimmerPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment(-1 + shimmerValue * 3, -1),
          end: Alignment(-0.5 + shimmerValue * 3, 1),
          colors: [
            Colors.white.withAlpha(0),
            Colors.white.withAlpha(40),
            Colors.white.withAlpha(0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        shimmerPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CardTexturePainter oldDelegate) {
    return oldDelegate.shimmerValue != shimmerValue ||
        oldDelegate.isHovered != isHovered;
  }
}
