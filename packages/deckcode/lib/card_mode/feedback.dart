import 'dart:math';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'card_visuals.dart';

final _samples = <String, Uint8List>{};

Future<void> playCue(String cue) async {
  try {
    await const MethodChannel('deckcode/window').invokeMethod<void>(
      'playCue',
      _samples.putIfAbsent(cue, () => _wave(cue)),
    );
  } on MissingPluginException {
    return;
  } on PlatformException {
    return;
  }
}

// Short mono PCM samples. Filtered noise for the stock, two damped partials
// for a ceramic chip. Generate once without loading an audio engine.
Uint8List _wave(String cue) {
  const rate = 22050;
  final n = cue == 'chip' ? 3700 : 2150;
  final bytes = ByteData(44 + n * 2);
  void word(int i, int v) => bytes.setUint16(i, v, Endian.little);
  void size(int i, int v) => bytes.setUint32(i, v, Endian.little);
  size(0, 0x46464952);
  size(4, 36 + n * 2);
  size(8, 0x45564157);
  size(12, 0x20746d66);
  size(16, 16);
  word(20, 1);
  word(22, 1);
  size(24, rate);
  size(28, rate * 2);
  word(32, 2);
  word(34, 16);
  size(36, 0x61746164);
  size(40, n * 2);
  final random = Random(12);
  var low = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / rate;
    final noise = random.nextDouble() * 2 - 1;
    low += .18 * (noise - low);
    final v = switch (cue) {
      'chip' =>
        (sin(2 * pi * 1420 * t) + .55 * sin(2 * pi * 2330 * t)) * exp(-39 * t),
      'paper' => (noise - low) * sin(pi * i / n) * .48,
      _ => low * exp(-25 * t) * 2,
    };
    bytes.setInt16(
      44 + i * 2,
      (v * 4600 * min(1, i / 18)).round(),
      Endian.little,
    );
  }
  return bytes.buffer.asUint8List();
}

void flyChips(BuildContext context, GlobalKey target, bool rare) {
  final overlay = Overlay.of(context);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final box = target.currentContext?.findRenderObject();
    if (!overlay.mounted ||
        box is! RenderBox ||
        !box.hasSize ||
        box.size.isEmpty) {
      return;
    }
    final end = box.localToGlobal(box.size.center(Offset.zero));
    final size = MediaQuery.sizeOf(overlay.context);
    final start = Offset(size.width * .49, size.height * .70);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            duration: Duration(milliseconds: rare ? 590 : 400),
            tween: Tween(begin: 0, end: 1),
            onEnd: () {
              entry.remove();
              entry.dispose();
            },
            builder: (context, t, _) => Stack(
              children: [
                for (var i = 0; i < (rare ? 5 : 2); i++)
                  _coin(start, end, ((t - i * .055) * 1.3).clamp(0, 1), i),
              ],
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
  });
}

Widget _coin(Offset from, Offset to, double t, int i) {
  final arc = sin(t * pi);
  final point =
      Offset.lerp(from, to, t)! + Offset(arc * (i - 1) * 26, -arc * 72);
  return Positioned(
    left: point.dx - 7,
    top: point.dy - 7,
    child: Opacity(
      opacity: min(1, arc * 5),
      child: Transform.rotate(
        angle: t * 4,
        child: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: CardVisuals.gold,
            border: Border.all(color: CardVisuals.stock, width: 2),
          ),
          child: const Center(
            child: Text(
              '♦',
              style: TextStyle(
                fontSize: 8,
                height: 1,
                color: CardVisuals.inkBlack,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
