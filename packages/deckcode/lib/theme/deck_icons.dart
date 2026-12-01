import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// Deckcode's own icons, drawn as pen strokes on a 24-unit grid: round caps,
/// round joins, one stroke weight, so they read as one hand. Use these instead
/// of Material icons.
enum DeckGlyph {
  terminal,
  sidebar,
  plus,
  folderPlus,
  chevronDown,
  chevronUp,
  chevronRight,
  sliders,
  usage,
  keyboard,
  person,
  branch,
  shuffle,
  play,
  pause,
  stop,
  trash,
  flag,
  close,
  copy,
  check,
  arrowUp,
  sparkle,
  refresh,
  sync,
  cpu,
  bulb,
  edit,
  search,
  file,
  trophy,
  cards,
  clock,
  minus,
  enter,
  folder,
  alert,
  info,
  question,
  code,
  shield,
  arrowRight,
  arrowUpRight,
  arrowDownLeft,
  flask,
  save,
  laptop,
  inbox,
  grip,
  scissors,
  circle,
  box,
  boxChecked,
  plug,
  paperclip,
  comment,
  image,
  command,
  option,
  shift,
}

class DeckIcon extends StatelessWidget {
  final DeckGlyph glyph;
  final double size;

  /// Defaults to the surrounding [IconTheme]'s colour, as an [Icon] would.
  final Color? color;

  /// Stroke weight in grid units (24 per side).
  final double weight;

  /// How far the glyph's frame is filled in, 0 to 1, for the "on" state of
  /// a toggle: the frame turns solid and the marks inside it become
  /// cut-outs. Only glyphs with a frame (terminal, sidebar) use it.
  final double fill;

  const DeckIcon(
    this.glyph, {
    super.key,
    this.size = 16,
    this.color,
    this.weight = 1.7,
    this.fill = 0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _GlyphPainter(
          glyph,
          color ?? IconTheme.of(context).color ?? const Color(0xFFEEE7D5),
          weight,
          fill,
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  final DeckGlyph glyph;
  final Color color;
  final double weight;
  final double fill;

  _GlyphPainter(this.glyph, this.color, this.weight, this.fill);

  /// Draws [marks] inside a solid [frame] filled to [fill]: the marks are
  /// cut out of the fill, and the frame's outline goes on top.
  void _framed(
    Canvas canvas,
    RRect frame,
    Paint stroke,
    void Function() marks, {
    Rect? only,
  }) {
    if (fill <= 0) {
      canvas.drawRRect(frame, stroke);
      marks();
      return;
    }
    canvas.saveLayer(frame.outerRect.inflate(2), Paint());
    marks();
    canvas.save();
    canvas.clipRRect(frame);
    canvas.drawRect(
      only ?? frame.outerRect,
      Paint()
        ..color = color.withValues(alpha: color.a * fill)
        ..blendMode = BlendMode.xor,
    );
    canvas.restore();
    canvas.restore();
    canvas.drawRRect(frame, stroke);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 24;
    canvas.scale(k);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = weight
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), stroke);
    void poly(List<double> pts, {bool close = false, Paint? paint}) {
      final p = Path()..moveTo(pts[0], pts[1]);
      for (var i = 2; i < pts.length; i += 2) {
        p.lineTo(pts[i], pts[i + 1]);
      }
      if (close) p.close();
      canvas.drawPath(p, paint ?? stroke);
    }

    void rrect(
      double l,
      double t,
      double r,
      double b,
      double rad, {
      Paint? paint,
    }) => canvas.drawRRect(
      RRect.fromLTRBR(l, t, r, b, Radius.circular(rad)),
      paint ?? stroke,
    );
    void dot(double x, double y, [double r = 1.1]) =>
        canvas.drawCircle(Offset(x, y), r, fill);

    switch (glyph) {
      case DeckGlyph.terminal:
        // A shell window: the prompt's chevron and a solid cursor block
        // waiting beside it.
        _framed(
          canvas,
          RRect.fromLTRBR(2.8, 4.8, 21.2, 19.2, const Radius.circular(3.6)),
          stroke,
          () {
            poly([7, 9.4, 10.2, 12, 7, 14.6]);
            rrect(12.4, 11.6, 15.8, 15.2, 1, paint: fill);
          },
        );
      case DeckGlyph.sidebar:
        // Filled, only the sidebar's own panel goes solid.
        _framed(
          canvas,
          RRect.fromLTRBR(3, 4.5, 21, 19.5, const Radius.circular(3.2)),
          stroke,
          () => line(9.5, 4.5, 9.5, 19.5),
          only: const Rect.fromLTRB(3, 4.5, 9.5, 19.5),
        );
      case DeckGlyph.plus:
        line(12, 5.5, 12, 18.5);
        line(5.5, 12, 18.5, 12);
      case DeckGlyph.folderPlus:
        final p = Path()
          ..moveTo(3, 7.5)
          ..quadraticBezierTo(3, 5, 5.5, 5)
          ..lineTo(9, 5)
          ..lineTo(11, 7.2)
          ..lineTo(18.5, 7.2)
          ..quadraticBezierTo(21, 7.2, 21, 9.7)
          ..lineTo(21, 16.5)
          ..quadraticBezierTo(21, 19, 18.5, 19)
          ..lineTo(5.5, 19)
          ..quadraticBezierTo(3, 19, 3, 16.5)
          ..close();
        canvas.drawPath(p, stroke);
        line(12, 10.5, 12, 15.5);
        line(9.5, 13, 14.5, 13);
      case DeckGlyph.chevronDown:
        poly([7, 10, 12, 15, 17, 10]);
      case DeckGlyph.chevronUp:
        poly([7, 14, 12, 9, 17, 14]);
      case DeckGlyph.chevronRight:
        poly([10, 7, 15, 12, 10, 17]);
      case DeckGlyph.sliders:
        line(4, 8, 6.4, 8);
        line(11.6, 8, 20, 8);
        line(4, 16, 12.4, 16);
        line(17.6, 16, 20, 16);
        canvas.drawCircle(const Offset(9, 8), 2.6, stroke);
        canvas.drawCircle(const Offset(15, 16), 2.6, stroke);
      case DeckGlyph.usage:
        line(6, 19, 6, 14);
        line(12, 19, 12, 9);
        line(18, 19, 18, 5);
      case DeckGlyph.keyboard:
        rrect(2.5, 6, 21.5, 18, 2.8);
        for (final x in const <double>[6.5, 10, 13.5, 17]) {
          dot(x, 10);
        }
        line(8, 14.2, 16, 14.2);
      case DeckGlyph.person:
        canvas.drawCircle(const Offset(12, 8.5), 3.6, stroke);
        final p = Path()
          ..moveTo(5, 20)
          ..quadraticBezierTo(5.5, 14, 12, 14)
          ..quadraticBezierTo(18.5, 14, 19, 20);
        canvas.drawPath(p, stroke);
      case DeckGlyph.branch:
        canvas.drawCircle(const Offset(7, 5.5), 2.2, stroke);
        canvas.drawCircle(const Offset(7, 18.5), 2.2, stroke);
        canvas.drawCircle(const Offset(17, 7.5), 2.2, stroke);
        line(7, 7.7, 7, 16.3);
        final p = Path()
          ..moveTo(17, 9.7)
          ..quadraticBezierTo(17, 14, 7, 15.5);
        canvas.drawPath(p, stroke);
      case DeckGlyph.shuffle:
        // Swap: one arrow out, one arrow back.
        line(5, 8.5, 18.5, 8.5);
        poly([15, 5, 18.5, 8.5, 15, 12]);
        line(19, 15.5, 5.5, 15.5);
        poly([9, 12, 5.5, 15.5, 9, 19]);
      case DeckGlyph.play:
        poly([8, 5.5, 18.5, 12, 8, 18.5], close: true, paint: fill);
        poly([8, 5.5, 18.5, 12, 8, 18.5], close: true);
      case DeckGlyph.pause:
        line(9, 6, 9, 18);
        line(15, 6, 15, 18);
      case DeckGlyph.stop:
        rrect(6.5, 6.5, 17.5, 17.5, 2.2, paint: fill);
      case DeckGlyph.trash:
        line(4.5, 7, 19.5, 7);
        poly([9.5, 7, 10, 4.5, 14, 4.5, 14.5, 7]);
        final p = Path()
          ..moveTo(6.5, 7)
          ..lineTo(7.5, 18)
          ..quadraticBezierTo(7.7, 19.5, 9.2, 19.5)
          ..lineTo(14.8, 19.5)
          ..quadraticBezierTo(16.3, 19.5, 16.5, 18)
          ..lineTo(17.5, 7);
        canvas.drawPath(p, stroke);
      case DeckGlyph.flag:
        line(6, 3.5, 6, 20.5);
        final p = Path()
          ..moveTo(6, 5)
          ..quadraticBezierTo(10, 3, 13, 5)
          ..quadraticBezierTo(16, 7, 19, 5)
          ..lineTo(19, 13)
          ..quadraticBezierTo(16, 15, 13, 13)
          ..quadraticBezierTo(10, 11, 6, 13);
        canvas.drawPath(p, stroke);
      case DeckGlyph.close:
        line(7, 7, 17, 17);
        line(17, 7, 7, 17);
      case DeckGlyph.copy:
        rrect(8.5, 8.5, 19.5, 19.5, 2.6);
        final p = Path()
          ..moveTo(15.5, 8.5)
          ..lineTo(15.5, 6.5)
          ..quadraticBezierTo(15.5, 4.5, 13.5, 4.5)
          ..lineTo(6.5, 4.5)
          ..quadraticBezierTo(4.5, 4.5, 4.5, 6.5)
          ..lineTo(4.5, 13.5)
          ..quadraticBezierTo(4.5, 15.5, 6.5, 15.5)
          ..lineTo(8.5, 15.5);
        canvas.drawPath(p, stroke);
      case DeckGlyph.check:
        poly([5.5, 12.5, 10, 17, 18.5, 7.5]);
      case DeckGlyph.arrowUp:
        line(12, 19, 12, 5.5);
        poly([6.5, 11, 12, 5.5, 17.5, 11]);
      case DeckGlyph.sparkle:
        final p = Path()
          ..moveTo(12, 3)
          ..quadraticBezierTo(13, 11, 21, 12)
          ..quadraticBezierTo(13, 13, 12, 21)
          ..quadraticBezierTo(11, 13, 3, 12)
          ..quadraticBezierTo(11, 11, 12, 3)
          ..close();
        canvas.drawPath(p, fill);
      case DeckGlyph.refresh:
        // One clockwise sweep with a gap at the top, its solid head set on
        // the arc's own tangent so it carries straight on into the gap.
        const c = Offset(12, 12);
        const r = 7.2;
        const start = -math.pi / 2 + 0.62;
        const sweep = math.pi * 2 - 1.24;
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          start,
          sweep,
          false,
          stroke,
        );
        const a = start + sweep;
        final out = Offset(math.cos(a), math.sin(a));
        final along = Offset(-math.sin(a), math.cos(a));
        final end = c + out * r;
        final head = Path()
          ..moveTo((end + along * 3.6).dx, (end + along * 3.6).dy)
          ..lineTo(
            (end + out * 3 - along * 0.5).dx,
            (end + out * 3 - along * 0.5).dy,
          )
          ..lineTo(
            (end - out * 3 - along * 0.5).dx,
            (end - out * 3 - along * 0.5).dy,
          )
          ..close();
        canvas.drawPath(head, fill);
        canvas.drawPath(
          head,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = weight * 0.5
            ..strokeJoin = StrokeJoin.round,
        );
      case DeckGlyph.sync:
        // Two arcs chasing each other clockwise, each ending in a solid
        // arrowhead that carries on past the end of its stroke.
        const c = Offset(12, 12);
        const r = 7.0;
        final box = Rect.fromCircle(center: c, radius: r);
        const sweep = math.pi * 0.62;
        for (final start in const [math.pi * 1.1, math.pi * 0.1]) {
          canvas.drawArc(box, start, sweep, false, stroke);
          final a = start + sweep;
          final out = Offset(math.cos(a), math.sin(a));
          final along = Offset(-math.sin(a), math.cos(a));
          final end = c + out * r;
          final head = Path()
            ..moveTo((end + along * 3.4).dx, (end + along * 3.4).dy)
            ..lineTo(
              (end + out * 2.9 - along * 0.6).dx,
              (end + out * 2.9 - along * 0.6).dy,
            )
            ..lineTo(
              (end - out * 2.9 - along * 0.6).dx,
              (end - out * 2.9 - along * 0.6).dy,
            )
            ..close();
          canvas.drawPath(head, fill);
          canvas.drawPath(
            head,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = weight * 0.5
              ..strokeJoin = StrokeJoin.round,
          );
        }
      case DeckGlyph.cpu:
        rrect(6.5, 6.5, 17.5, 17.5, 2.4);
        rrect(9.8, 9.8, 14.2, 14.2, 0.8);
        for (final v in const <double>[9.5, 14.5]) {
          line(v, 3.5, v, 6.5);
          line(v, 17.5, v, 20.5);
          line(3.5, v, 6.5, v);
          line(17.5, v, 20.5, v);
        }
      case DeckGlyph.bulb:
        final p = Path()
          ..moveTo(9.3, 16)
          ..quadraticBezierTo(9.3, 13.8, 7.8, 12.4)
          ..arcToPoint(
            const Offset(16.2, 12.4),
            radius: const Radius.circular(6),
            largeArc: true,
          )
          ..quadraticBezierTo(14.7, 13.8, 14.7, 16)
          ..close();
        canvas.drawPath(p, stroke);
        line(9.8, 19.3, 14.2, 19.3);
      case DeckGlyph.edit:
        final p = Path()
          ..moveTo(5, 19)
          ..lineTo(5.6, 15.4)
          ..lineTo(15.4, 5.6)
          ..quadraticBezierTo(16.8, 4.2, 18.2, 5.6)
          ..quadraticBezierTo(19.8, 7.2, 18.4, 8.6)
          ..lineTo(8.6, 18.4)
          ..close();
        canvas.drawPath(p, stroke);
        line(13.6, 7.4, 16.6, 10.4);
      case DeckGlyph.search:
        canvas.drawCircle(const Offset(10.5, 10.5), 5.8, stroke);
        line(14.8, 14.8, 19.5, 19.5);
      case DeckGlyph.file:
        final p = Path()
          ..moveTo(13.5, 3.5)
          ..lineTo(7.5, 3.5)
          ..quadraticBezierTo(5.5, 3.5, 5.5, 5.5)
          ..lineTo(5.5, 18.5)
          ..quadraticBezierTo(5.5, 20.5, 7.5, 20.5)
          ..lineTo(16.5, 20.5)
          ..quadraticBezierTo(18.5, 20.5, 18.5, 18.5)
          ..lineTo(18.5, 8.5)
          ..close();
        canvas.drawPath(p, stroke);
        poly([13.5, 3.5, 13.5, 8.5, 18.5, 8.5]);
      case DeckGlyph.trophy:
        final p = Path()
          ..moveTo(7.5, 4.5)
          ..lineTo(16.5, 4.5)
          ..lineTo(16.5, 9)
          ..quadraticBezierTo(16.5, 14, 12, 14)
          ..quadraticBezierTo(7.5, 14, 7.5, 9)
          ..close();
        canvas.drawPath(p, stroke);
        final l = Path()
          ..moveTo(7.5, 6.5)
          ..quadraticBezierTo(3.5, 6.5, 4.5, 9.5)
          ..quadraticBezierTo(5.2, 11.2, 8, 11.5);
        final r = Path()
          ..moveTo(16.5, 6.5)
          ..quadraticBezierTo(20.5, 6.5, 19.5, 9.5)
          ..quadraticBezierTo(18.8, 11.2, 16, 11.5);
        canvas.drawPath(l, stroke);
        canvas.drawPath(r, stroke);
        line(12, 14, 12, 17.5);
        line(8.5, 19.5, 15.5, 19.5);
      case DeckGlyph.cards:
        canvas.save();
        canvas.translate(12, 13);
        canvas.rotate(-0.22);
        rrect(-7.5, -8, 2.5, 6, 1.8);
        canvas.restore();
        canvas.save();
        canvas.translate(12, 13);
        canvas.rotate(0.18);
        rrect(-2, -8.5, 8, 5.5, 1.8);
        canvas.restore();
      case DeckGlyph.clock:
        canvas.drawCircle(const Offset(12, 12), 8, stroke);
        poly([12, 7.5, 12, 12, 15, 14]);
      case DeckGlyph.minus:
        line(5.5, 12, 18.5, 12);
      case DeckGlyph.enter:
        // The return key's hooked arrow.
        final p = Path()
          ..moveTo(18.5, 5.5)
          ..lineTo(18.5, 11)
          ..quadraticBezierTo(18.5, 14, 15.5, 14)
          ..lineTo(5.5, 14);
        canvas.drawPath(p, stroke);
        poly([9.5, 10, 5.5, 14, 9.5, 18]);
      case DeckGlyph.folder:
        final p = Path()
          ..moveTo(3, 7.5)
          ..quadraticBezierTo(3, 5, 5.5, 5)
          ..lineTo(9, 5)
          ..lineTo(11, 7.2)
          ..lineTo(18.5, 7.2)
          ..quadraticBezierTo(21, 7.2, 21, 9.7)
          ..lineTo(21, 16.5)
          ..quadraticBezierTo(21, 19, 18.5, 19)
          ..lineTo(5.5, 19)
          ..quadraticBezierTo(3, 19, 3, 16.5)
          ..close();
        canvas.drawPath(p, stroke);
      case DeckGlyph.alert:
        canvas.drawCircle(const Offset(12, 12), 8.5, stroke);
        line(12, 7.6, 12, 12.6);
        dot(12, 16.2, 1.15);
      case DeckGlyph.info:
        canvas.drawCircle(const Offset(12, 12), 8.5, stroke);
        line(12, 11, 12, 16.4);
        dot(12, 7.9, 1.15);
      case DeckGlyph.question:
        canvas.drawCircle(const Offset(12, 12), 8.5, stroke);
        final p = Path()
          ..moveTo(9.4, 9.6)
          ..quadraticBezierTo(9.6, 7.2, 12, 7.2)
          ..quadraticBezierTo(14.6, 7.2, 14.6, 9.6)
          ..quadraticBezierTo(14.6, 11.2, 12, 12.2)
          ..lineTo(12, 13.4);
        canvas.drawPath(p, stroke);
        dot(12, 16.4, 1.1);
      case DeckGlyph.code:
        poly([8, 7.5, 3.5, 12, 8, 16.5]);
        poly([16, 7.5, 20.5, 12, 16, 16.5]);
        line(13.6, 5.5, 10.4, 18.5);
      case DeckGlyph.shield:
        final p = Path()
          ..moveTo(12, 3.5)
          ..lineTo(19, 6)
          ..lineTo(19, 11.5)
          ..quadraticBezierTo(19, 17.5, 12, 20.5)
          ..quadraticBezierTo(5, 17.5, 5, 11.5)
          ..lineTo(5, 6)
          ..close();
        canvas.drawPath(p, stroke);
        poly([8.8, 12, 11.2, 14.4, 15.4, 9.6]);
      case DeckGlyph.arrowRight:
        line(5, 12, 18.5, 12);
        poly([13, 6.5, 18.5, 12, 13, 17.5]);
      case DeckGlyph.arrowUpRight:
        line(7, 17, 17, 7);
        poly([9.5, 7, 17, 7, 17, 14.5]);
      case DeckGlyph.arrowDownLeft:
        line(17, 7, 7, 17);
        poly([7, 9.5, 7, 17, 14.5, 17]);
      case DeckGlyph.flask:
        final p = Path()
          ..moveTo(9.5, 3.8)
          ..lineTo(9.5, 9.5)
          ..lineTo(4.8, 17.6)
          ..quadraticBezierTo(4, 20, 6.6, 20)
          ..lineTo(17.4, 20)
          ..quadraticBezierTo(20, 20, 19.2, 17.6)
          ..lineTo(14.5, 9.5)
          ..lineTo(14.5, 3.8);
        canvas.drawPath(p, stroke);
        line(8, 3.8, 16, 3.8);
        line(7.2, 14.5, 16.8, 14.5);
      case DeckGlyph.save:
        line(12, 4, 12, 14.5);
        poly([7.5, 10, 12, 14.5, 16.5, 10]);
        poly([4.5, 15, 4.5, 19.5, 19.5, 19.5, 19.5, 15]);
      case DeckGlyph.laptop:
        rrect(5, 5.5, 19, 15.5, 1.8);
        final p = Path()
          ..moveTo(2.5, 18.5)
          ..lineTo(21.5, 18.5);
        canvas.drawPath(p, stroke);
      case DeckGlyph.inbox:
        final p = Path()
          ..moveTo(3.5, 13)
          ..lineTo(6.5, 5.5)
          ..lineTo(17.5, 5.5)
          ..lineTo(20.5, 13)
          ..lineTo(20.5, 17.5)
          ..quadraticBezierTo(20.5, 19.5, 18.5, 19.5)
          ..lineTo(5.5, 19.5)
          ..quadraticBezierTo(3.5, 19.5, 3.5, 17.5)
          ..close();
        canvas.drawPath(p, stroke);
        poly([3.5, 13, 8.5, 13, 9.8, 15.5, 14.2, 15.5, 15.5, 13, 20.5, 13]);
      case DeckGlyph.grip:
        for (final y in const <double>[7, 12, 17]) {
          dot(9.2, y, 1.3);
          dot(14.8, y, 1.3);
        }
      case DeckGlyph.scissors:
        canvas.drawCircle(const Offset(7, 17), 2.6, stroke);
        canvas.drawCircle(const Offset(17, 17), 2.6, stroke);
        line(8.8, 15.1, 17.5, 4.5);
        line(15.2, 15.1, 6.5, 4.5);
      case DeckGlyph.circle:
        canvas.drawCircle(const Offset(12, 12), 7.5, stroke);
      case DeckGlyph.box:
        rrect(4.5, 4.5, 19.5, 19.5, 3.2);
      case DeckGlyph.boxChecked:
        // The tick is cut out of the box, so it shows what's behind.
        canvas.saveLayer(const Rect.fromLTRB(3, 3, 21, 21), Paint());
        rrect(4.5, 4.5, 19.5, 19.5, 3.2, paint: fill);
        canvas.drawPath(
          Path()
            ..moveTo(8, 12.3)
            ..lineTo(10.8, 15)
            ..lineTo(16.2, 9.2),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = weight * 1.1
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..blendMode = BlendMode.clear,
        );
        canvas.restore();
      case DeckGlyph.plug:
        line(9.5, 3.5, 9.5, 7.5);
        line(14.5, 3.5, 14.5, 7.5);
        final p = Path()
          ..moveTo(6.5, 7.5)
          ..lineTo(17.5, 7.5)
          ..lineTo(17.5, 11)
          ..quadraticBezierTo(17.5, 15.5, 12, 15.5)
          ..quadraticBezierTo(6.5, 15.5, 6.5, 11)
          ..close();
        canvas.drawPath(p, stroke);
        line(12, 15.5, 12, 20.5);
      case DeckGlyph.paperclip:
        final p = Path()
          ..moveTo(15.5, 8)
          ..lineTo(15.5, 16)
          ..quadraticBezierTo(15.5, 20, 11.5, 20)
          ..quadraticBezierTo(7.5, 20, 7.5, 16)
          ..lineTo(7.5, 6.5)
          ..quadraticBezierTo(7.5, 3.8, 10.2, 3.8)
          ..quadraticBezierTo(12.8, 3.8, 12.8, 6.5)
          ..lineTo(12.8, 15.5)
          ..quadraticBezierTo(12.8, 16.8, 11.5, 16.8)
          ..quadraticBezierTo(10.2, 16.8, 10.2, 15.5)
          ..lineTo(10.2, 8);
        canvas.drawPath(p, stroke);
      case DeckGlyph.comment:
        final p = Path()
          ..moveTo(7, 4.5)
          ..lineTo(17, 4.5)
          ..quadraticBezierTo(20, 4.5, 20, 7.5)
          ..lineTo(20, 13.5)
          ..quadraticBezierTo(20, 16.5, 17, 16.5)
          ..lineTo(11, 16.5)
          ..lineTo(7, 20)
          ..lineTo(7, 16.5)
          ..quadraticBezierTo(4, 16.5, 4, 13.5)
          ..lineTo(4, 7.5)
          ..quadraticBezierTo(4, 4.5, 7, 4.5)
          ..close();
        canvas.drawPath(p, stroke);
      case DeckGlyph.image:
        rrect(3.5, 5, 20.5, 19, 2.8);
        canvas.drawCircle(const Offset(9, 10), 1.6, stroke);
        poly([3.8, 17.2, 9.5, 12.8, 13, 15.5, 16, 13, 20.2, 16.4]);
      case DeckGlyph.command:
        // ⌘: four sides run out into a loop at each corner; each loop opens
        // toward the middle, where its two sides meet it.
        line(9.5, 7, 9.5, 17);
        line(14.5, 7, 14.5, 17);
        line(7, 9.5, 17, 9.5);
        line(7, 14.5, 17, 14.5);
        for (final (c, start) in const [
          (Offset(7, 7), math.pi / 2),
          (Offset(17, 7), math.pi),
          (Offset(17, 17), math.pi * 1.5),
          (Offset(7, 17), 0.0),
        ]) {
          canvas.drawArc(
            Rect.fromCircle(center: c, radius: 2.5),
            start,
            math.pi * 1.5,
            false,
            stroke,
          );
        }
      case DeckGlyph.option:
        // ⌥
        poly([4.5, 7, 9, 7, 15, 17, 19.5, 17]);
        line(14, 7, 19.5, 7);
      case DeckGlyph.shift:
        // ⇧: a hollow arrow.
        poly([
          12,
          4.5,
          19.5,
          12,
          15.5,
          12,
          15.5,
          19,
          8.5,
          19,
          8.5,
          12,
          4.5,
          12,
        ], close: true);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.weight != weight ||
      old.fill != fill;
}
