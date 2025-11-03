import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';

/// Builder for staggered animations on list items
class StaggeredListBuilder extends StatelessWidget {
  final int itemCount;
  final Widget Function(BuildContext, int, Animation<double>) itemBuilder;
  final Duration staggerDelay;
  final Duration duration;
  final Axis scrollDirection;

  const StaggeredListBuilder({
    required this.itemCount,
    required this.itemBuilder,
    this.staggerDelay = const Duration(milliseconds: 100),
    this.duration = const Duration(milliseconds: 300),
    this.scrollDirection = Axis.vertical,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: scrollDirection,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          itemCount,
          (index) => _StaggeredItem(
            delay: staggerDelay * index,
            duration: duration,
            child: itemBuilder(context, index, _AlwaysCompleteAnimation()),
          ),
        ),
      ),
    );
  }
}

class _StaggeredItem extends StatefulWidget {
  final Duration delay;
  final Duration duration;
  final Widget child;

  const _StaggeredItem({
    required this.delay,
    required this.duration,
    required this.child,
  });

  @override
  State<_StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<_StaggeredItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: widget.duration,
      vsync: this,
    );

    Future.delayed(widget.delay, () {
      if (mounted) {
        _animationController.forward();
      }
    });

    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(-0.1, 0),
          end: Offset.zero,
        ).animate(_animation),
        child: widget.child,
      ),
    );
  }
}

/// Helper animation class that always returns 1.0 (complete)
class _AlwaysCompleteAnimation extends Animation<double> {
  @override
  void addListener(VoidCallback listener) {}

  @override
  void addStatusListener(AnimationStatusListener listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  void removeStatusListener(AnimationStatusListener listener) {}

  @override
  AnimationStatus get status => AnimationStatus.completed;

  @override
  double get value => 1.0;
}

/// Smooth scale + fade transition on widget appearance
class ScaleFadeIn extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Duration delay;
  final Curve curve;

  const ScaleFadeIn({
    required this.child,
    this.duration = const Duration(milliseconds: 300),
    this.delay = Duration.zero,
    this.curve = Curves.easeOut,
    Key? key,
  }) : super(key: key);

  @override
  State<ScaleFadeIn> createState() => _ScaleFadeInState();
}

class _ScaleFadeInState extends State<ScaleFadeIn>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: widget.duration,
      vsync: this,
    );

    Future.delayed(widget.delay, () {
      if (mounted) {
        _animationController.forward();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animation = CurvedAnimation(
      parent: _animationController,
      curve: widget.curve,
    );

    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
        child: widget.child,
      ),
    );
  }
}

/// Animated button with press feedback
class AnimatedPressButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onPressed;
  final Duration duration;
  final double scale;

  const AnimatedPressButton({
    required this.child,
    required this.onPressed,
    this.duration = const Duration(milliseconds: 150),
    this.scale = 0.95,
    Key? key,
  }) : super(key: key);

  @override
  State<AnimatedPressButton> createState() => _AnimatedPressButtonState();
}

class _AnimatedPressButtonState extends State<AnimatedPressButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    _isPressed = true;
    _animationController.forward();
  }

  void _onPointerUp(PointerUpEvent event) {
    _isPressed = false;
    _animationController.reverse();
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      child: ScaleTransition(
        scale: Tween<double>(begin: 1, end: widget.scale).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        ),
        child: widget.child,
      ),
    );
  }
}

/// Hover effect builder
class HoverEffect extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final double scaleOnHover;
  final Color? hoverColor;

  const HoverEffect({
    required this.child,
    this.duration = const Duration(milliseconds: 200),
    this.scaleOnHover = 1.02,
    this.hoverColor,
    Key? key,
  }) : super(key: key);

  @override
  State<HoverEffect> createState() => _HoverEffectState();
}

class _HoverEffectState extends State<HoverEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  bool _isHovering = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onEnter(PointerEvent event) {
    setState(() => _isHovering = true);
    _animationController.forward();
  }

  void _onExit(PointerEvent event) {
    setState(() => _isHovering = false);
    _animationController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: _onEnter,
      onExit: _onExit,
      child: ScaleTransition(
        scale: Tween<double>(begin: 1, end: widget.scaleOnHover).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        ),
        child: widget.child,
      ),
    );
  }
}

/// Smooth color transition
class ColorTransition extends StatefulWidget {
  final Color targetColor;
  final Widget child;
  final Duration duration;

  const ColorTransition({
    required this.targetColor,
    required this.child,
    this.duration = DesignSystem.durationNormal,
    Key? key,
  }) : super(key: key);

  @override
  State<ColorTransition> createState() => _ColorTransitionState();
}

class _ColorTransitionState extends State<ColorTransition>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Color?> _colorAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
  }

  @override
  void didUpdateWidget(ColorTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetColor != widget.targetColor) {
      _animationController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

/// Animated progress indicator
class AnimatedProgressBar extends StatefulWidget {
  final double value; // 0.0 to 1.0
  final Duration duration;
  final Color? backgroundColor;
  final Color? valueColor;
  final double height;

  const AnimatedProgressBar({
    required this.value,
    this.duration = DesignSystem.durationNormal,
    this.backgroundColor,
    this.valueColor,
    this.height = 4.0,
    Key? key,
  }) : super(key: key);

  @override
  State<AnimatedProgressBar> createState() => _AnimatedProgressBarState();
}

class _AnimatedProgressBarState extends State<AnimatedProgressBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
  }

  @override
  void didUpdateWidget(AnimatedProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _animationController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.height / 2),
      child: LinearProgressIndicator(
        value: widget.value,
        minHeight: widget.height,
        backgroundColor: widget.backgroundColor ??
            colorScheme.surfaceVariant.withValues(alpha: 0.5),
        valueColor: AlwaysStoppedAnimation(
          widget.valueColor ?? colorScheme.primary,
        ),
      ),
    );
  }
}
