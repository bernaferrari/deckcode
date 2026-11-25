import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:simple_cmd/theme/app_type.dart';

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
    'copilot' => (const Color(0xFF6E40C9), _Mark.letter),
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

enum _Mark { burst, knot, star, cube, brackets, cards, prompt, letter }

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
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          final d = Offset(math.cos(a), math.sin(a));
          canvas.drawLine(c + d * s * 0.1, c + d * s * 0.48, stroke);
        }
      case _Mark.knot:
        for (var i = 0; i < 3; i++) {
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(i * math.pi / 3);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: s * 0.36,
                height: s * 0.88,
              ),
              Radius.circular(s * 0.18),
            ),
            stroke..strokeWidth = s * 0.09,
          );
          canvas.restore();
        }
      case _Mark.star:
        final p = Path()
          ..moveTo(c.dx, 0)
          ..quadraticBezierTo(c.dx, c.dy, s, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, s)
          ..quadraticBezierTo(c.dx, c.dy, 0, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, 0)
          ..close();
        canvas.drawPath(p, fill);
      case _Mark.cube:
        final p = Path()
          ..moveTo(c.dx, s * 0.04)
          ..lineTo(s * 0.94, s * 0.28)
          ..lineTo(s * 0.94, s * 0.72)
          ..lineTo(c.dx, s * 0.96)
          ..lineTo(s * 0.06, s * 0.72)
          ..lineTo(s * 0.06, s * 0.28)
          ..close();
        canvas.drawPath(p, stroke..strokeWidth = s * 0.1);
        canvas.drawLine(Offset(s * 0.06, s * 0.28), c, stroke);
        canvas.drawLine(Offset(s * 0.94, s * 0.28), c, stroke);
        canvas.drawLine(c, Offset(c.dx, s * 0.96), stroke);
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
