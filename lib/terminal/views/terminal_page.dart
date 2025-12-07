import 'package:dev_cleaner/terminal/bloc/terminal_bloc.dart';
import 'package:dev_cleaner/terminal/views/command_input.dart';
import 'package:dev_cleaner/terminal/widgets/output_renderer.dart';
import 'package:dev_cleaner/terminal/widgets/thinking_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class TerminalPage extends StatelessWidget {
  const TerminalPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => TerminalBloc(),
      child: const TerminalView(),
    );
  }
}

class TerminalView extends StatefulWidget {
  const TerminalView({super.key});

  @override
  State<TerminalView> createState() => _TerminalViewState();
}

class _TerminalViewState extends State<TerminalView> {
  final ScrollController _scrollController = ScrollController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Agentic TermUX'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              context.read<TerminalBloc>().add(ClearTerminal());
            },
            tooltip: 'Clear Terminal',
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: BlocBuilder<TerminalBloc, TerminalState>(
              builder: (context, state) {
                // Auto-scroll to bottom on new entries
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      _scrollController.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  }
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: state.entries.length + (state.isBusy ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == state.entries.length) {
                      return ThinkingWidget(
                        message: state.statusMessage ?? "Thinking...",
                      );
                    }
                    final entry = state.entries[index];
                    return OutputRenderer(entry: entry);
                  },
                );
              },
            ),
          ),
          BlocBuilder<TerminalBloc, TerminalState>(
            builder: (context, state) {
              return CommandInput(
                isBusy: state.isBusy,
                onSubmit: (command) {
                  context.read<TerminalBloc>().add(CommandSubmitted(command));
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
