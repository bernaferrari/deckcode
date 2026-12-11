import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/app_type.dart';
import 'card_visuals.dart';

class HandTally extends StatefulWidget {
  final int chips;
  final double mult;
  final List<(String, int)> chipItems;
  final List<(String, double)> multItems;

  /// Count up, rather than showing the result straight away: only for the
  /// hand that just finished.
  final bool animate;

  const HandTally({
    super.key,
    required this.chips,
    required this.mult,
    this.chipItems = const [],
    this.multItems = const [],
    this.animate = false,
  });

  @override
  State<HandTally> createState() => _HandTallyState();
}

class _HandTallyState extends State<HandTally>
    with SingleTickerProviderStateMixin {
  /// Tallies already counted up, so scrolling back never replays one.
  static final _played = <Key?>{};

  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate && _played.add(widget.key)) {
      // Only the latest turn can animate. Bound this across long sessions.
      if (_played.length > 128) {
        _played.remove(_played.first);
      }
      _c.forward();
    } else {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(
    double t,
    double a,
    double b, [
    Curve c = Curves.easeOut,
  ]) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  String get _why => [
    for (final (label, n) in widget.chipItems)
      '${n >= 0 ? '+' : '−'}${n.abs()}  $label',
    for (final (label, m) in widget.multItems)
      '×${(m + 1).toStringAsFixed(_decimals(m + 1))}  $label',
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final operand = AppType.mono(
      size: 12.5,
      weight: FontWeight.w600,
      color: CardVisuals.chalk,
    );
    final sign = AppType.mono(size: 12.5, color: CardVisuals.chalkMuted);
    return Tooltip(
      message: _why,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final chips = (widget.chips * _seg(t, 0, 0.4)).round();
          final mult = 1 + (widget.mult - 1) * _seg(t, 0.3, 0.6);
          final land = _seg(t, 0.62, 1, Curves.easeOutBack);
          final exact = widget.chips * widget.mult;
          final total = exact.round();
          // Reads as a sum: what the work earned, times how well the hand
          // was played, equals the chips won. Rounded payouts say so.
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$chips', style: operand),
              Text(' × ', style: sign),
              Text(
                mult.toStringAsFixed(_decimals(widget.mult)),
                style: operand,
              ),
              Text(exact == total ? ' = ' : ' ≈ ', style: sign),
              Opacity(
                opacity: land.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.7 + 0.3 * land,
                  alignment: Alignment.centerLeft,
                  child: ChipBadge(value: total),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Chips won, on a small gold poker chip: the table's currency.
class ChipBadge extends StatelessWidget {
  final int value;
  final double size;

  /// Writes the value as a gain, "+100": chips a turn added to the pot,
  /// as opposed to a running total.
  final bool gain;
  const ChipBadge({
    super.key,
    required this.value,
    this.size = 13,
    this.gain = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(3, 2, size * 0.7, 2),
      decoration: BoxDecoration(
        color: CardVisuals.gold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: CardVisuals.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            size: Size.square(size + 3),
            painter: const _GoldChipPainter(),
          ),
          SizedBox(width: size * 0.45),
          Text(
            gain ? '+$value' : '$value',
            style: AppType.mono(
              size: size,
              weight: FontWeight.w700,
              color: CardVisuals.gold,
            ),
          ),
        ],
      ),
    );
  }
}

/// A tiny poker chip: gold disc, notched rim, inner ring.
class _GoldChipPainter extends CustomPainter {
  const _GoldChipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = CardVisuals.gold);
    final notch = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = r * 0.34
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 6; i++) {
      final a = i * 3.14159 / 3;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * 0.83),
        a - 0.18,
        0.36,
        false,
        notch,
      );
    }
    canvas.drawCircle(
      c,
      r * 0.5,
      Paint()
        ..color = const Color(0xFF8A6A1E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12,
    );
  }

  @override
  bool shouldRepaint(_GoldChipPainter old) => false;
}

/// How many decimals a multiplier needs, up to two: 4, 3.5, 2.25. The
/// count-up uses the same, so the line keeps its width.
int _decimals(double m) {
  final two = m.toStringAsFixed(2);
  if (two.endsWith('00')) return 0;
  return two.endsWith('0') ? 1 : 2;
}
