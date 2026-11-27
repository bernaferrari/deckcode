import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/app_type.dart';
import 'card_deck.dart';

/// A table cloth: the felt under the lamp, its edges, and the pocket.
class TableCloth {
  final String name;

  /// What the cloth is like, in a few words.
  final String blurb;
  final Color feltLight;
  final Color felt;
  final Color feltDeep;
  final Color pocket;

  const TableCloth(
    this.name,
    this.blurb,
    this.feltLight,
    this.felt,
    this.feltDeep,
    this.pocket,
  );

  // New cloths go at the end: the choice is saved by position.
  static const all = [
    TableCloth(
      'Baize',
      'The card-room green',
      Color(0xFF24503D),
      Color(0xFF1B4232),
      Color(0xFF123024),
      Color(0xFF0F271D),
    ),
    TableCloth(
      'Midnight',
      'A late game under a cool lamp',
      Color(0xFF243F66),
      Color(0xFF1B3152),
      Color(0xFF13223B),
      Color(0xFF0F1B30),
    ),
    TableCloth(
      'Claret',
      'Deep red, like an old club',
      Color(0xFF572632),
      Color(0xFF451D27),
      Color(0xFF32141B),
      Color(0xFF281016),
    ),
    TableCloth(
      'Teal',
      'Green with a little sea in it',
      Color(0xFF1E4D52),
      Color(0xFF173E43),
      Color(0xFF102E32),
      Color(0xFF0C2629),
    ),
    TableCloth(
      'Slate',
      'Quiet grey that stays out of the way',
      Color(0xFF363A3F),
      Color(0xFF2B2E33),
      Color(0xFF1F2226),
      Color(0xFF191B1E),
    ),
    TableCloth(
      'Plum',
      'Dusky violet, soft on the eyes',
      Color(0xFF4A2E57),
      Color(0xFF3B2446),
      Color(0xFF2B1A33),
      Color(0xFF23152A),
    ),
    TableCloth(
      'Tobacco',
      'Warm brown leather and lamplight',
      Color(0xFF54402C),
      Color(0xFF443323),
      Color(0xFF32251A),
      Color(0xFF291E15),
    ),
    TableCloth(
      'Ink',
      'Nearly black, for the darkest rooms',
      Color(0xFF22283A),
      Color(0xFF1A1F2E),
      Color(0xFF121622),
      Color(0xFF0E111B),
    ),
  ];
}

/// Card-room palette: baize felt, chalk for text on the felt, cream card
/// stock, and the two inks of a printed deck.
abstract final class CardVisuals {
  // Felt: whichever table cloth is laid (Settings, Appearance).
  static TableCloth cloth = TableCloth.all.first;
  static Color get feltLight => cloth.feltLight;
  static Color get felt => cloth.felt;
  static Color get feltDeep => cloth.feltDeep;
  static Color get pocket => cloth.pocket;

  // Chalk: text and rules drawn on the felt
  static const Color chalk = Color(0xFFEEE7D5);
  static Color get chalkMuted => chalk.withValues(alpha: 0.64);
  static Color get chalkFaint => chalk.withValues(alpha: 0.38);
  static Color get rule => chalk.withValues(alpha: 0.13);

  // Card stock and inks
  static const Color stock = Color(0xFFF5EFE0);
  static const Color stockEdge = Color(0xFFD8CDB4);
  static const Color inkBlack = Color(0xFF1D1B18);
  static const Color inkRed = Color(0xFFB0281F);
  static const Color inkMutedOnStock = Color(0xFF6E665A);
  static const Color backRed = Color(0xFF8C2A22);

  /// Red that reads on felt: failures and "needs you".
  static const Color alarm = Color(0xFFE8857D);

  /// Brass: rewards, fresh cards, cleared goals.
  static const Color gold = Color(0xFFE2B04A);

  /// The one dark surface for anything that floats over the table: menus,
  /// popovers and dialogs. Cream card stock is the other, for things you
  /// hold (a card, the forge, the model picker).
  static Color get panel => Color.lerp(feltDeep, Colors.black, 0.36)!;
  static Color get panelEdge => chalk.withValues(alpha: 0.1);

  static const double cardRadius = 7;
  static const double controlRadius = 8;

  /// Menus and popovers that hang off a control.
  static const double popoverRadius = 12;

  /// Dialogs that sit over the whole table.
  static const double dialogRadius = 16;

  /// Black for spades and clubs, red for hearts and diamonds.
  static Color ink(CardSuit suit) => switch (suit) {
    CardSuit.hearts || CardSuit.diamonds => inkRed,
    _ => inkBlack,
  };

  /// What each suit means on this table.
  static String suitRole(CardSuit suit) => switch (suit) {
    CardSuit.clubs => 'Context',
    CardSuit.spades => 'Code',
    CardSuit.diamonds => 'Verify',
    CardSuit.hearts => 'Craft',
    CardSuit.special => 'Wild',
  };

  /// Shadow for a physical card resting on, or lifted above, the felt.
  static List<BoxShadow> cardShadow({double lift = 0}) => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.28 + lift * 0.1),
      blurRadius: 2 + lift * 14,
      offset: Offset(0, 1 + lift * 8),
    ),
  ];
}

/// Vector suit pip, drawn rather than typeset so it renders identically
/// regardless of font fallback.
class SuitPip extends StatelessWidget {
  final CardSuit suit;
  final double size;
  final Color color;

  const SuitPip({
    super.key,
    required this.suit,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SuitPipPainter(suit: suit, color: color),
      ),
    );
  }
}

class _SuitPipPainter extends CustomPainter {
  final CardSuit suit;
  final Color color;

  _SuitPipPainter({required this.suit, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    switch (suit) {
      case CardSuit.diamonds:
        final path = Path()
          ..moveTo(cx, h * 0.04)
          ..quadraticBezierTo(w * 0.62, h * 0.32, w * 0.86, cy)
          ..quadraticBezierTo(w * 0.62, h * 0.68, cx, h * 0.96)
          ..quadraticBezierTo(w * 0.38, h * 0.68, w * 0.14, cy)
          ..quadraticBezierTo(w * 0.38, h * 0.32, cx, h * 0.04)
          ..close();
        canvas.drawPath(path, paint);

      case CardSuit.hearts:
        final path = Path()
          ..moveTo(cx, h * 0.92)
          ..cubicTo(w * 0.02, h * 0.58, w * 0.02, h * 0.18, w * 0.28, h * 0.12)
          ..cubicTo(w * 0.41, h * 0.09, cx, h * 0.19, cx, h * 0.3)
          ..cubicTo(cx, h * 0.19, w * 0.59, h * 0.09, w * 0.72, h * 0.12)
          ..cubicTo(w * 0.98, h * 0.18, w * 0.98, h * 0.58, cx, h * 0.92)
          ..close();
        canvas.drawPath(path, paint);

      case CardSuit.spades:
        final path = Path()
          ..moveTo(cx, h * 0.04)
          ..cubicTo(w * 0.98, h * 0.4, w * 0.96, h * 0.76, w * 0.68, h * 0.74)
          ..cubicTo(w * 0.57, h * 0.73, w * 0.53, h * 0.68, cx, h * 0.62)
          ..cubicTo(w * 0.47, h * 0.68, w * 0.43, h * 0.73, w * 0.32, h * 0.74)
          ..cubicTo(w * 0.04, h * 0.76, w * 0.02, h * 0.4, cx, h * 0.04)
          ..close();
        canvas.drawPath(path, paint);
        canvas.drawPath(_stem(w, h, cx, h * 0.6), paint);

      case CardSuit.clubs:
        final r = w * 0.21;
        canvas.drawCircle(Offset(cx, h * 0.27), r, paint);
        canvas.drawCircle(Offset(w * 0.28, h * 0.56), r, paint);
        canvas.drawCircle(Offset(w * 0.72, h * 0.56), r, paint);
        canvas.drawCircle(Offset(cx, h * 0.48), r * 0.75, paint);
        canvas.drawPath(_stem(w, h, cx, h * 0.52), paint);

      case CardSuit.special:
        final path = Path();
        for (int i = 0; i < 8; i++) {
          final angle = -math.pi / 2 + i * math.pi / 4;
          final radius = i.isEven ? w * 0.48 : w * 0.16;
          final x = cx + math.cos(angle) * radius;
          final y = cy + math.sin(angle) * radius;
          i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        path.close();
        canvas.drawPath(path, paint);
    }
  }

  Path _stem(double w, double h, double cx, double top) => Path()
    ..moveTo(cx, top)
    ..quadraticBezierTo(cx, h * 0.86, w * 0.3, h * 0.96)
    ..lineTo(w * 0.7, h * 0.96)
    ..quadraticBezierTo(cx, h * 0.86, cx, top)
    ..close();

  @override
  bool shouldRepaint(covariant _SuitPipPainter oldDelegate) =>
      oldDelegate.suit != suit || oldDelegate.color != color;
}

/// The printed backs a deck can have (Settings, Appearance). Saved by
/// position, so new ones go at the end.
enum CardBack {
  lattice('Lattice', 'The classic red'),
  harbour('Harbour', 'Lattice in navy ink'),
  deco('Deco', 'Black and brass');

  final String label;
  final String blurb;
  const CardBack(this.label, this.blurb);

  /// The back every deck on the table is printed with right now.
  static final current = ValueNotifier<CardBack>(CardBack.lattice);
}

/// Printed card back: a cream margin around the chosen design. Repaints
/// when the design changes, wherever the card is.
class CardBackPainter extends CustomPainter {
  /// A fixed design, for previews; otherwise the deck's current one.
  final CardBack? design;

  CardBackPainter({this.design})
    : super(repaint: design == null ? CardBack.current : null);

  static const _navy = Color(0xFF233A5E);
  static const _ebony = Color(0xFF1E1C1A);

  @override
  void paint(Canvas canvas, Size size) {
    final back = design ?? CardBack.current.value;
    final margin = math.max(3.0, size.width * 0.07);
    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        margin,
        margin,
        size.width - margin * 2,
        size.height - margin * 2,
      ),
      const Radius.circular(3),
    );

    switch (back) {
      case CardBack.lattice || CardBack.harbour:
        canvas.drawRRect(
          inner,
          Paint()
            ..color = back == CardBack.lattice ? CardVisuals.backRed : _navy,
        );
        canvas.save();
        canvas.clipRRect(inner);
        final line = Paint()
          ..color = CardVisuals.stock.withValues(alpha: 0.38)
          ..strokeWidth = 0.8;
        const step = 6.0;
        final span = size.width + size.height;
        for (double d = -span; d < span; d += step) {
          canvas.drawLine(
            Offset(d, 0),
            Offset(d + size.height, size.height),
            line,
          );
          canvas.drawLine(
            Offset(d, size.height),
            Offset(d + size.height, 0),
            line,
          );
        }
        canvas.restore();
        canvas.drawRRect(
          inner.deflate(2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = CardVisuals.stock.withValues(alpha: 0.7),
        );
      case CardBack.deco:
        canvas.drawRRect(inner, Paint()..color = _ebony);
        // Frames stepping in toward the middle, brass fading as they go.
        final frame = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;
        final gap = math.max(2.5, inner.width * 0.07);
        for (var i = 0; i < 4; i++) {
          final r = inner.deflate(2 + gap * i);
          if (r.width < 8 || r.height < 8) break;
          frame.color = CardVisuals.gold.withValues(alpha: 0.75 - i * 0.15);
          canvas.drawRRect(r, frame);
        }
        // A brass diamond at the centre.
        final c = inner.center;
        final d = math.min(inner.width, inner.height) * 0.16;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - d * 1.3)
            ..lineTo(c.dx + d, c.dy)
            ..lineTo(c.dx, c.dy + d * 1.3)
            ..lineTo(c.dx - d, c.dy)
            ..close(),
          Paint()..color = CardVisuals.gold.withValues(alpha: 0.85),
        );
    }
  }

  @override
  bool shouldRepaint(covariant CardBackPainter oldDelegate) =>
      oldDelegate.design != design;
}

/// Keyboard keys drawn as small caps. ⌘, ⇧, ⌥ and ⏎ are icons, so they never
/// depend on a font having the glyph; anything else is set as text.
class KeyCaps extends StatelessWidget {
  final String keys;
  final Color color;
  final double size;

  const KeyCaps(this.keys, {super.key, required this.color, this.size = 15});

  static const _icons = {
    '⌘': Icons.keyboard_command_key_rounded,
    '⏎': Icons.keyboard_return_rounded,
    '⇧': Icons.arrow_upward_rounded,
    '⌥': Icons.keyboard_option_key_rounded,
  };

  /// "⌘⏎" is two keys, "esc" is one.
  static List<String> split(String keys) {
    final out = <String>[];
    var word = '';
    for (final ch in keys.characters) {
      if (_icons.containsKey(ch)) {
        if (word.isNotEmpty) out.add(word);
        word = '';
        out.add(ch);
      } else if (ch == ' ' || ch == '+') {
        if (word.isNotEmpty) out.add(word);
        word = '';
      } else {
        word += ch;
      }
    }
    if (word.isNotEmpty) out.add(word);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final parts = split(keys);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, part) in parts.indexed) ...[
          if (i > 0) const SizedBox(width: 2),
          Container(
            height: size,
            constraints: BoxConstraints(minWidth: size),
            padding: const EdgeInsets.symmetric(horizontal: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3.5),
              border: Border.all(color: color.withValues(alpha: 0.45)),
            ),
            child: _icons[part] != null
                ? Icon(_icons[part], size: size * 0.66, color: color)
                : Text(
                    part,
                    style: AppType.mono(
                      size: size * 0.62,
                      color: color,
                      height: 1,
                    ),
                  ),
          ),
        ],
      ],
    );
  }
}
