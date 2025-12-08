import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';

class CommandInput extends ConsumerStatefulWidget {
  const CommandInput({super.key});

  @override
  ConsumerState<CommandInput> createState() => _CommandInputState();
}

class _CommandInputState extends ConsumerState<CommandInput> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      setState(() {});
    });
  }

  void _submit() {
    final text = _controller.text;
    if (text.isEmpty) return;

    ref.read(terminalProvider.notifier).submitCommand(text);
    _controller.clear();
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    // Watch state to disable input if thinking (optional)
    // final state = ref.watch(terminalProvider);
    // For now we assume always enabled for immediate echo comfort
    const isThinking = false;

    return Container(
      padding: const EdgeInsets.all(16),
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          Text('>', style: GoogleFonts.ibmPlexMono(color: Colors.green)),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              style: GoogleFonts.ibmPlexMono(),
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: 'Type a command...',
              ),
              onSubmitted: (_) => _submit(),
              enabled: !isThinking,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_upward, size: 20),
            onPressed: _controller.text.isNotEmpty ? _submit : null,
            tooltip: 'Submit',
          ),
        ],
      ),
    );
  }
}
