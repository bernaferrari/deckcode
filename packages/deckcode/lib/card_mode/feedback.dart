import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/services.dart';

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

// Short mono PCM samples of filtered noise. Generate once without loading
// an audio engine.
Uint8List _wave(String cue) {
  const rate = 22050;
  const n = 2150;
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
