import 'dart:async';

import 'package:flutter/material.dart';
import 'package:simple_cmd/terminal/models/chat_message.dart';
import 'package:simple_cmd/theme/app_type.dart';
import 'package:simple_cmd/theme/deck_icons.dart';

String formatSeconds(Duration d) {
  final s = d.inSeconds;
  if (s < 1) return 'a moment';
  if (s < 60) return '${s}s';
  return '${d.inMinutes}m ${s % 60}s';
}

/// The agent's reasoning. While [live] it streams the latest lines; after, it
/// folds to one line that opens on click.
class ThoughtBlock extends StatefulWidget {
  final ThoughtMessage thought;
  final bool live;

  const ThoughtBlock({super.key, required this.thought, required this.live});

  @override
  State<ThoughtBlock> createState() => _ThoughtBlockState();
}

class _ThoughtBlockState extends State<ThoughtBlock> {
  bool _open = false;
  bool _hovered = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(ThoughtBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  void _syncTicker() {
    if (widget.live && _ticker == null) {
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    } else if (!widget.live) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final onSurface = colorScheme.onSurface;
    final text = widget.thought.text.trim();
    final live = widget.live;
    final elapsed = live
        ? DateTime.now().difference(widget.thought.timestamp)
        : widget.thought.duration;
    final bodyStyle = AppType.sans(
      size: 12.5,
      color: onSurface.withValues(alpha: 0.6),
    ).copyWith(height: 1.5);

    final header = MouseRegion(
      cursor: live ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: live ? null : () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (live)
                Breathing(
                  child: Text(
                    'Thinking',
                    style: AppType.sans(
                      size: 12.5,
                      weight: FontWeight.w500,
                      color: onSurface,
                    ),
                  ),
                )
              else
                Text(
                  'Thought for ${formatSeconds(elapsed)}',
                  style: AppType.sans(
                    size: 12.5,
                    color: onSurface.withValues(alpha: _hovered ? 0.85 : 0.55),
                  ),
                ),
              if (live) ...[
                const SizedBox(width: 8),
                Text(
                  formatSeconds(elapsed),
                  style: AppType.mono(
                    size: 10.5,
                    color: onSurface.withValues(alpha: 0.4),
                  ),
                ),
              ] else
                AnimatedRotation(
                  turns: _open ? 0.25 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: DeckIcon(
                    DeckGlyph.chevronRight,
                    size: 14,
                    color: onSurface.withValues(alpha: _hovered ? 0.85 : 0.45),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    Widget body;
    if (live) {
      // Only the newest lines, fading out at the top as they scroll away.
      body = ShaderMask(
        // Older lines soften at the top; never fully vanish mid-sentence.
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x33000000), Colors.black],
          stops: [0, 0.45],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 76),
          child: SingleChildScrollView(
            reverse: true,
            physics: const NeverScrollableScrollPhysics(),
            child: Text(text, style: bodyStyle),
          ),
        ),
      );
    } else if (_open) {
      body = Text(text, style: bodyStyle);
    } else {
      body = const SizedBox(width: double.infinity);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: Container(
              width: double.infinity,
              padding: live || _open
                  ? const EdgeInsets.only(top: 4, bottom: 2)
                  : EdgeInsets.zero,
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fades its child in and out while something is in progress.
class Breathing extends StatefulWidget {
  final Widget child;
  const Breathing({super.key, required this.child});

  @override
  State<Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<Breathing>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(
      begin: 0.45,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
    child: widget.child,
  );
}
