import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Pointer, keyboard and assistive activation for Deckcode's painted controls.
class DeckButton extends StatefulWidget {
  const DeckButton({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.selected,
    this.onFocusChange,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
  });

  final VoidCallback? onTap;
  final ValueChanged<bool>? onFocusChange;
  final Widget child;
  final String? label;
  final bool? selected;
  final GestureTapDownCallback? onTapDown;
  final GestureTapUpCallback? onTapUp;
  final GestureTapCancelCallback? onTapCancel;

  @override
  State<DeckButton> createState() => _DeckButtonState();
}

class _DeckButtonState extends State<DeckButton> {
  bool _showFocus = false;

  @override
  Widget build(BuildContext context) {
    final tap = widget.onTap;
    return Semantics(
      button: true,
      enabled: tap != null,
      selected: widget.selected,
      label: widget.label,
      onTap: tap,
      excludeSemantics: widget.label != null,
      child: FocusableActionDetector(
        enabled: tap != null,
        onFocusChange: widget.onFocusChange,
        onShowFocusHighlight: (value) => setState(() => _showFocus = value),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              tap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          onTapDown: widget.onTapDown,
          onTapUp: widget.onTapUp,
          onTapCancel: widget.onTapCancel,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: _showFocus
                ? ShapeDecoration(
                    shape:
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                          side: const BorderSide(color: Color(0xFF25221E)),
                        ) +
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                          side: const BorderSide(
                            color: Color(0xFFF0C46A),
                            width: 2,
                          ),
                        ),
                  )
                : const BoxDecoration(),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
