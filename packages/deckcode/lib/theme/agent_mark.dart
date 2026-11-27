import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/app_type.dart';

/// A small mark for each agent, so the picker and settings read at a glance.
/// Drawn by hand in each agent's own colour rather than copied logos.
class AgentMark extends StatelessWidget {
  /// The agent's id ('claude-code', 'codex', 'demo', 'local', ...).
  final String id;
  final String name;
  final double size;

  const AgentMark({
    super.key,
    required this.id,
    required this.name,
    this.size = 18,
  });

  static (Color, _Mark) _style(String id) => switch (id) {
    'claude-code' => (const Color(0xFFD97757), _Mark.burst),
    'codex' => (const Color(0xFF1F1F1F), _Mark.knot),
    'gemini-cli' => (const Color(0xFF4C7BF4), _Mark.star),
    'copilot' => (const Color(0xFF24292F), _Mark.pilot),
    'cursor' => (const Color(0xFF151515), _Mark.cube),
    'opencode' => (const Color(0xFF2B2B2B), _Mark.brackets),
    'goose' => (const Color(0xFF3A3A3A), _Mark.letter),
    'qwen' => (const Color(0xFF615CED), _Mark.letter),
    'demo' => (const Color(0xFFB0281F), _Mark.cards),
    'local' => (const Color(0xFF2E4A3D), _Mark.prompt),
    _ => (
      HSLColor.fromAHSL(1, (id.hashCode % 360).toDouble(), 0.4, 0.4).toColor(),
      _Mark.letter,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (color, mark) = _style(id);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      alignment: Alignment.center,
      child: mark == _Mark.letter
          ? Text(
              name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: AppType.sans(
                size: size * 0.56,
                weight: FontWeight.w700,
                color: Colors.white,
              ).copyWith(height: 1),
            )
          : CustomPaint(
              size: Size.square(size * 0.64),
              painter: _MarkPainter(mark),
            ),
    );
  }
}

enum _Mark { burst, knot, star, cube, pilot, brackets, cards, prompt, letter }

class _MarkPainter extends CustomPainter {
  final _Mark mark;
  _MarkPainter(this.mark);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = Colors.white;

    switch (mark) {
      case _Mark.burst:
        // Tapered rays of uneven length, the way a hand-cut spark looks.
        const lengths = [
          0.5,
          0.4,
          0.47,
          0.38,
          0.5,
          0.42,
          0.46,
          0.37,
          0.49,
          0.41,
          0.45,
          0.39,
        ];
        final rays = Path();
        for (var i = 0; i < lengths.length; i++) {
          final a = -math.pi / 2 + i * 2 * math.pi / lengths.length;
          final d = Offset(math.cos(a), math.sin(a));
          final n = Offset(-d.dy, d.dx);
          final base = s * 0.03;
          final tip = s * 0.046;
          final end = c + d * s * lengths[i];
          rays.addPath(
            Path()
              ..moveTo(c.dx + n.dx * base, c.dy + n.dy * base)
              ..lineTo(end.dx + n.dx * tip, end.dy + n.dy * tip)
              ..arcToPoint(
                Offset(end.dx - n.dx * tip, end.dy - n.dy * tip),
                radius: Radius.circular(tip),
              )
              ..lineTo(c.dx - n.dx * base, c.dy - n.dy * base)
              ..close(),
            Offset.zero,
          );
        }
        rays.addOval(Rect.fromCircle(center: c, radius: s * 0.07));
        canvas.drawPath(rays, fill);
      case _Mark.knot:
        // Six rounded links around a hexagonal hole, each turned 60°.
        final link = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.062
          ..strokeJoin = StrokeJoin.round;
        for (var i = 0; i < 6; i++) {
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(i * math.pi / 3);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(s * 0.07, -s * 0.44, s * 0.24, s * 0.5),
              Radius.circular(s * 0.12),
            ),
            link,
          );
          canvas.restore();
        }
      case _Mark.star:
        // Four points drawn in toward a full, soft middle.
        final k = s * 0.06;
        final p = Path()
          ..moveTo(c.dx, 0)
          ..cubicTo(
            c.dx + k * 0.3,
            c.dy - k * 2.4,
            c.dx + k * 2.4,
            c.dy - k * 0.3,
            s,
            c.dy,
          )
          ..cubicTo(
            c.dx + k * 2.4,
            c.dy + k * 0.3,
            c.dx + k * 0.3,
            c.dy + k * 2.4,
            c.dx,
            s,
          )
          ..cubicTo(
            c.dx - k * 0.3,
            c.dy + k * 2.4,
            c.dx - k * 2.4,
            c.dy + k * 0.3,
            0,
            c.dy,
          )
          ..cubicTo(
            c.dx - k * 2.4,
            c.dy - k * 0.3,
            c.dx - k * 0.3,
            c.dy - k * 2.4,
            c.dx,
            0,
          )
          ..close();
        canvas.drawPath(p, fill);
      case _Mark.cube:
        // An isometric cube lit from the top left: three faces, three tones.
        final top = Offset(c.dx, s * 0.04);
        final mid = Offset(c.dx, s * 0.5);
        final bottom = Offset(c.dx, s * 0.96);
        final l1 = Offset(s * 0.1, s * 0.27);
        final l2 = Offset(s * 0.1, s * 0.73);
        final r1 = Offset(s * 0.9, s * 0.27);
        final r2 = Offset(s * 0.9, s * 0.73);
        Path face(List<Offset> pts) => Path()..addPolygon(pts, true);
        canvas.drawPath(
          face([top, r1, mid, l1]),
          Paint()..color = Colors.white,
        );
        canvas.drawPath(
          face([l1, mid, bottom, l2]),
          Paint()..color = Colors.white.withValues(alpha: 0.62),
        );
        canvas.drawPath(
          face([mid, r1, r2, bottom]),
          Paint()..color = Colors.white.withValues(alpha: 0.32),
        );
      case _Mark.pilot:
        // A pilot's head: a round helmet and two goggles.
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(s * 0.06, s * 0.2, s * 0.94, s * 0.9),
            Radius.circular(s * 0.3),
          ),
          stroke..strokeWidth = s * 0.1,
        );
        for (final x in [s * 0.17, s * 0.53]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, s * 0.3, s * 0.3, s * 0.22),
              Radius.circular(s * 0.1),
            ),
            stroke..strokeWidth = s * 0.08,
          );
        }
        final eye = Paint()..color = Colors.white;
        for (final x in [s * 0.38, s * 0.62]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(x, s * 0.7),
                width: s * 0.08,
                height: s * 0.16,
              ),
              Radius.circular(s * 0.04),
            ),
            eye,
          );
        }
      case _Mark.brackets:
        canvas.drawRect(
          Rect.fromLTWH(s * 0.12, s * 0.12, s * 0.76, s * 0.76),
          stroke..strokeWidth = s * 0.12,
        );
        canvas.drawRect(
          Rect.fromLTWH(s * 0.36, s * 0.36, s * 0.28, s * 0.28),
          fill,
        );
      case _Mark.cards:
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(-0.2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(-s * 0.08, 0),
              width: s * 0.56,
              height: s * 0.8,
            ),
            Radius.circular(s * 0.1),
          ),
          stroke..strokeWidth = s * 0.1,
        );
        canvas.restore();
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(0.2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(s * 0.1, 0),
              width: s * 0.56,
              height: s * 0.8,
            ),
            Radius.circular(s * 0.1),
          ),
          fill,
        );
        canvas.restore();
      case _Mark.prompt:
        final p = Path()
          ..moveTo(s * 0.12, s * 0.22)
          ..lineTo(s * 0.46, s * 0.5)
          ..lineTo(s * 0.12, s * 0.78);
        canvas.drawPath(p, stroke);
        canvas.drawLine(
          Offset(s * 0.56, s * 0.8),
          Offset(s * 0.9, s * 0.8),
          stroke,
        );
      case _Mark.letter:
        break;
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.mark != mark;
}
