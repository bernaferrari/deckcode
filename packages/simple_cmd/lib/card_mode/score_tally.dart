import 'package:flutter/material.dart';
import 'package:simple_cmd/theme/app_type.dart';
import 'card_visuals.dart';

/// Chips count up, the multiplier ticks, then the hand's score lands.
/// Replays whenever [playKey] changes.
class ScoreTally extends StatefulWidget {
  final int chips;
  final double multiplier;
  final Object playKey;

  const ScoreTally({
    super.key,
    required this.chips,
    required this.multiplier,
    required this.playKey,
  });

  @override
  State<ScoreTally> createState() => _ScoreTallyState();
}

class _ScoreTallyState extends State<ScoreTally>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..forward();

  @override
  void didUpdateWidget(ScoreTally oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playKey != widget.playKey) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double t, double a, double b, [Curve curve = Curves.easeOut]) =>
      curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        final chips = (widget.chips * _seg(t, 0.0, 0.38)).round();
        final multT = _seg(t, 0.3, 0.6);
        final mult = 1 + (widget.multiplier - 1) * multT;
        final totalT = _seg(t, 0.66, 1.0, Curves.easeOutBack);
        final total = (widget.chips * widget.multiplier).round();

        final num = AppType.mono(
          size: 14,
          weight: FontWeight.w600,
          color: CardVisuals.chalk,
        );
        final op = AppType.mono(size: 13, color: CardVisuals.chalkFaint);

        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            SizedBox(
              width: 34,
              child: Text('$chips', textAlign: TextAlign.right, style: num),
            ),
            Text('  ×  ', style: op),
            Opacity(
              opacity: 0.35 + 0.65 * multT,
              child: Text(mult.toStringAsFixed(1), style: num),
            ),
            Opacity(
              opacity: totalT.clamp(0.0, 1.0),
              child: Text('  =  ', style: op),
            ),
            Opacity(
              opacity: totalT.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.6 + 0.4 * totalT,
                alignment: Alignment.centerLeft,
                child: Text(
                  '$total',
                  style: AppType.serif(
                    size: 20,
                    weight: FontWeight.w600,
                    color: CardVisuals.stock,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// An integer that rolls to its new value instead of jumping.
class RollingNumber extends StatelessWidget {
  final int value;
  final TextStyle style;

  const RollingNumber({super.key, required this.value, required this.style});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}', style: style),
    );
  }
}
