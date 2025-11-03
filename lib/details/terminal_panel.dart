import 'package:dev_cleaner/app/cubit/process_cubit.dart';
import 'package:dev_cleaner/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/app.dart';

/// An ActionDispatcher that logs all the actions that it invokes.
class LoggingActionDispatcher extends ActionDispatcher {
  @override
  Object? invokeAction(
    covariant Action<Intent> action,
    covariant Intent intent, [
    BuildContext? context,
  ]) {
    print('Action invoked: $action($intent) from $context');
    super.invokeAction(action, intent, context);
    return null;
  }
}

class SelectUpIntent extends Intent {
  const SelectUpIntent();
}

class SelectDownIntent extends Intent {
  const SelectDownIntent();
}

class UpdateTextAction extends Action<Intent> {
  UpdateTextAction(this.controller, this.onSelectChanged);

  final TextEditingController controller;
  final String? Function() onSelectChanged;

  @override
  Object? invoke(Intent intent) {
    final String? text = onSelectChanged();
    if (text != null) {
      controller.value = controller.value.copyWith(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    return null;
  }
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

class TerminalPanel extends StatefulWidget {
  final Color containerColor;

  const TerminalPanel({
    required this.containerColor,
    Key? key,
  }) : super(key: key);

  @override
  _TerminalPanelState createState() => _TerminalPanelState();
}

class _TerminalPanelState extends State<TerminalPanel> {
  late final terminalController = TextEditingController();
  late final terminalFocusNode = FocusNode();
  late final rawFocusNode = FocusNode();
  int terminalHistoryIndex = 0;

  @override
  void dispose() {
    terminalController.dispose();
    terminalFocusNode.dispose();
    rawFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Container(
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: widget.containerColor,
            borderRadius: BorderRadius.circular(defaultBorderRadius),
          ),
          child: BlocListener<ProcessCubit, ProcessItem>(
            listener: (context, state) {
              if (state.isRunning) {
                terminalFocusNode.requestFocus();
              }
            },
            child: BlocBuilder<ProcessCubit, ProcessItem>(
              builder: (context, state) {
                return Column(
                  children: [
                    // Show empty state if no outputs and not running
                    if (state.outputs.isEmpty && !state.isRunning)
                      Expanded(
                        child: Center(
                          child: Text(
                            'Run a workflow to see output',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      )
                    // Show terminal output
                    else
                      Expanded(
                        child: state.outputs.isEmpty
                            ? LoadingState(message: 'Process running...')
                            : ListView.builder(
                                padding: const EdgeInsets.all(16.0),
                                itemCount: state.outputs.length,
                                itemBuilder: (context, index) {
                                  return Text(
                                    state.outputs[index].data,
                                    // style: Theme.of(context).textTheme.bodyMedium,
                                    style: GoogleFonts.jetBrainsMono(
                                      fontSize: 13,
                                      color: getTerminalLineColor(
                                          context, state.outputs[index].type),
                                      fontWeight: FontWeight.w300,
                                    ),
                                  );
                                },
                              ),
                      ),
                    if (state.isRunning)
                      SizedBox(
                        height: 2,
                        child: LinearProgressIndicator(),
                      ),
                    Shortcuts(
                      shortcuts: <ShortcutActivator, Intent>{
                        SingleActivator(LogicalKeyboardKey.arrowUp):
                            SelectUpIntent(),
                        SingleActivator(LogicalKeyboardKey.arrowDown):
                            SelectDownIntent(),
                      },
                      child: Actions(
                        // dispatcher: LoggingActionDispatcher(),
                        actions: <Type, Action<Intent>>{
                          SelectUpIntent: UpdateTextAction(
                            terminalController,
                            () {
                              if (terminalHistoryIndex > 0) {
                                terminalHistoryIndex -= 1;
                              }
                              return state.inputs[terminalHistoryIndex];
                            },
                          ),
                          SelectDownIntent: UpdateTextAction(
                            terminalController,
                            () {
                              if (terminalHistoryIndex <
                                  state.inputs.length - 1) {
                                terminalHistoryIndex += 1;
                                return state.inputs[terminalHistoryIndex];
                              } else {
                                if (terminalHistoryIndex <
                                    state.inputs.length) {
                                  terminalHistoryIndex += 1;
                                }
                                return "";
                              }
                            },
                          ),
                        },
                        child: TextFormField(
                          controller: terminalController,
                          textAlignVertical: TextAlignVertical.center,
                          focusNode: terminalFocusNode,
                          onFieldSubmitted: (value) {
                            terminalHistoryIndex = state.inputs.length + 1;
                            context.read<ProcessCubit>().sendCommand(value);
                            terminalController.clear();
                            terminalFocusNode.requestFocus();
                          },
                          decoration: InputDecoration(
                            prefixIcon: Icon(
                              PhosphorIcons.caretRight(PhosphorIconsStyle.regular),
                              size: 16,
                            ),
                            // suffixIcon: state.isRunning ? _CircularLoading() : null,
                            hintStyle: GoogleFonts.jetBrainsMono(
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w300,
                            ),
                            enabledBorder: InputBorder.none,
                            border: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                      ),
                    )
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Color getTerminalLineColor(BuildContext context, TerminalLineType type) {
    switch (type) {
      case TerminalLineType.input:
        return Theme.of(context).colorScheme.primary;
      case TerminalLineType.output:
        return Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8);
      case TerminalLineType.error:
        return Theme.of(context).colorScheme.error;
    }
  }
}

class _CircularLoading extends StatefulWidget {
  const _CircularLoading({Key? key}) : super(key: key);

  @override
  _CircularLoadingState createState() => _CircularLoadingState();
}

class _CircularLoadingState extends State<_CircularLoading> {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 16,
      height: 16,
      child: Center(
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor:
                AlwaysStoppedAnimation(Theme.of(context).colorScheme.primary),
          ),
        ),
      ),
    );
  }
}
