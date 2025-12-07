import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class CommandInput extends StatefulWidget {
  final Function(String) onSubmit;
  final bool isBusy;

  const CommandInput({super.key, required this.onSubmit, this.isBusy = false});

  @override
  State<CommandInput> createState() => _CommandInputState();
}

class _CommandInputState extends State<CommandInput> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    final text = _controller.text;
    if (text.trim().isNotEmpty && !widget.isBusy) {
      widget.onSubmit(text);
      _controller.clear();
      // Keep focus
      _focusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0, right: 12.0),
            child: Icon(Icons.keyboard_arrow_right, color: colorScheme.primary),
          ),
          Expanded(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.enter): () {
                  if (!ShiftPressed.isShiftPressed) {
                    _handleSubmit();
                  }
                },
              },
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                style: GoogleFonts.ibmPlexMono(fontSize: 15),
                maxLines: 8,
                minLines: 1,
                decoration: InputDecoration(
                  hintText: widget.isBusy ? 'Processing...' : 'Ask output...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                ),
                onSubmitted: (_) {
                  // Handled by CallbackShortcuts mainly, but good backup
                  _handleSubmit();
                },
              ),
            ),
          ),
          if (widget.isBusy)
            Padding(
              padding: const EdgeInsets.only(bottom: 12.0, left: 8.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              onPressed: _handleSubmit,
              icon: Icon(Icons.send_rounded),
              color: colorScheme.primary,
            ),
        ],
      ),
    );
  }
}

class ShiftPressed {
  static bool get isShiftPressed =>
      HardwareKeyboard.instance.logicalKeysPressed.contains(
        LogicalKeyboardKey.shiftLeft,
      ) ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(
        LogicalKeyboardKey.shiftRight,
      );
}
