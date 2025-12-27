import 'package:flutter/material.dart';

/// Animated typing indicator that shows when agent is thinking
/// Shows three dots that pulse in sequence
class TypingIndicator extends StatefulWidget {
  final Color? color;
  final double dotSize;
  final Duration duration;

  const TypingIndicator({
    super.key,
    this.color,
    this.dotSize = 8,
    this.duration = const Duration(milliseconds: 1200),
  });

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDot(color, 0),
          const SizedBox(width: 4),
          _buildDot(color, 0.2),
          const SizedBox(width: 4),
          _buildDot(color, 0.4),
          const SizedBox(width: 8),
          Text(
            'Thinking',
            style: TextStyle(
              color: color.withValues(alpha: 0.7),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(Color color, double delay) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // Create staggered bounce effect
        final progress = (_controller.value - delay) % 1.0;
        final bounce =
            progress < 0.5
                ? Curves.easeOut.transform(progress * 2)
                : Curves.easeIn.transform(1 - (progress - 0.5) * 2);

        return Transform.translate(
          offset: Offset(0, -4 * bounce),
          child: Container(
            width: widget.dotSize,
            height: widget.dotSize,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.6 + 0.4 * bounce),
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}

/// Message that animates in with slide and fade
class AnimatedMessage extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Curve curve;

  const AnimatedMessage({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.easeOutCubic,
  });

  @override
  State<AnimatedMessage> createState() => _AnimatedMessageState();
}

class _AnimatedMessageState extends State<AnimatedMessage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    _slideAnimation = Tween<double>(
      begin: 20,
      end: 0,
    ).animate(CurvedAnimation(parent: _controller, curve: widget.curve));

    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: widget.curve));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _slideAnimation.value),
          child: Opacity(opacity: _fadeAnimation.value, child: widget.child),
        );
      },
    );
  }
}

/// Input field with glowing focus effect
class GlowingTextField extends StatefulWidget {
  final TextEditingController controller;
  final void Function(String)? onSubmitted;
  final String hintText;
  final Color? glowColor;

  const GlowingTextField({
    super.key,
    required this.controller,
    this.onSubmitted,
    this.hintText = 'Type a message...',
    this.glowColor,
  });

  @override
  State<GlowingTextField> createState() => _GlowingTextFieldState();
}

class _GlowingTextFieldState extends State<GlowingTextField>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowController;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final glowColor = widget.glowColor ?? colorScheme.primary;

    return AnimatedBuilder(
      animation: _glowController,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow:
                _isFocused
                    ? [
                      BoxShadow(
                        color: glowColor.withValues(
                          alpha: 0.3 * _glowController.value,
                        ),
                        blurRadius: 12,
                        spreadRadius: 2,
                      ),
                    ]
                    : null,
          ),
          child: child,
        );
      },
      child: Focus(
        onFocusChange: (focused) {
          setState(() => _isFocused = focused);
          if (focused) {
            _glowController.forward();
          } else {
            _glowController.reverse();
          }
        },
        child: TextField(
          controller: widget.controller,
          onSubmitted: widget.onSubmitted,
          decoration: InputDecoration(
            hintText: widget.hintText,
            hintStyle: TextStyle(
              color: colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            filled: true,
            fillColor: colorScheme.surfaceContainerHighest,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide(
                color: glowColor.withValues(alpha: 0.5),
                width: 2,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            suffixIcon: IconButton(
              icon: Icon(Icons.send_rounded, color: glowColor),
              onPressed: () {
                if (widget.controller.text.isNotEmpty) {
                  widget.onSubmitted?.call(widget.controller.text);
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 3D Tilt card effect that follows mouse (Balatro-style)
class TiltCard extends StatefulWidget {
  final Widget child;
  final double maxTilt;
  final Duration duration;
  final BorderRadius? borderRadius;
  final List<BoxShadow>? shadows;
  final bool enableShine;

  const TiltCard({
    super.key,
    required this.child,
    this.maxTilt = 10,
    this.duration = const Duration(milliseconds: 150),
    this.borderRadius,
    this.shadows,
    this.enableShine = true,
  });

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> {
  double _rotateX = 0;
  double _rotateY = 0;
  double _shineX = 0.5;
  double _shineY = 0.5;
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) {
        setState(() {
          _isHovered = false;
          _rotateX = 0;
          _rotateY = 0;
          _shineX = 0.5;
          _shineY = 0.5;
        });
      },
      onHover: (event) {
        final size = context.size;
        if (size == null) return;

        final x = event.localPosition.dx / size.width;
        final y = event.localPosition.dy / size.height;

        setState(() {
          _rotateY = (x - 0.5) * widget.maxTilt;
          _rotateX = (0.5 - y) * widget.maxTilt;
          _shineX = x;
          _shineY = y;
        });
      },
      child: AnimatedContainer(
        duration: widget.duration,
        curve: Curves.easeOut,
        transform:
            Matrix4.identity()
              ..setEntry(3, 2, 0.001) // Perspective
              ..rotateX(_rotateX * 3.14159 / 180)
              ..rotateY(_rotateY * 3.14159 / 180),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius ?? BorderRadius.circular(16),
          boxShadow:
              _isHovered
                  ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 20,
                      offset: Offset(_rotateY * 0.5, -_rotateX * 0.5 + 10),
                    ),
                  ]
                  : widget.shadows,
        ),
        child: ClipRRect(
          borderRadius: widget.borderRadius ?? BorderRadius.circular(16),
          child: Stack(
            children: [
              widget.child,
              if (widget.enableShine && _isHovered)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(_shineX * 2 - 1, _shineY * 2 - 1),
                          radius: 1,
                          colors: [
                            Colors.white.withValues(alpha: 0.15),
                            Colors.white.withValues(alpha: 0.05),
                            Colors.transparent,
                          ],
                          stops: const [0, 0.3, 1],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pulsing connection status indicator
class StatusIndicator extends StatefulWidget {
  final bool isConnected;
  final double size;

  const StatusIndicator({super.key, required this.isConnected, this.size = 8});

  @override
  State<StatusIndicator> createState() => _StatusIndicatorState();
}

class _StatusIndicatorState extends State<StatusIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    if (widget.isConnected) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(StatusIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isConnected != oldWidget.isConnected) {
      if (widget.isConnected) {
        _controller.repeat(reverse: true);
      } else {
        _controller.stop();
        _controller.reset();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isConnected ? Colors.green : Colors.grey;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow:
                widget.isConnected
                    ? [
                      BoxShadow(
                        color: color.withValues(
                          alpha: 0.4 + 0.3 * _controller.value,
                        ),
                        blurRadius: 4 + 4 * _controller.value,
                        spreadRadius: 1 * _controller.value,
                      ),
                    ]
                    : null,
          ),
        );
      },
    );
  }
}
