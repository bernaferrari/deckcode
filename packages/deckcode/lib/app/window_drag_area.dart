import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Makes the empty parts of [child] behave like a title bar: drag to move
/// the window, double-click to zoom it. Buttons and other controls inside
/// still get their clicks; only what falls through to the background moves
/// the window.
class WindowDragArea extends StatelessWidget {
  final Widget child;
  const WindowDragArea({super.key, required this.child});

  static const _channel = MethodChannel('deckcode/window');

  static bool get _enabled => !kIsWeb && Platform.isMacOS;

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return child;
    return Stack(
      children: [
        Positioned.fill(
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              PanGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                    () => PanGestureRecognizer(),
                    (r) =>
                        r.onStart = (_) =>
                            _channel.invokeMethod<void>('startDrag'),
                  ),
              DoubleTapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    DoubleTapGestureRecognizer
                  >(
                    () => DoubleTapGestureRecognizer(),
                    (r) =>
                        r.onDoubleTap = () =>
                            _channel.invokeMethod<void>('doubleClick'),
                  ),
            },
          ),
        ),
        child,
      ],
    );
  }
}
