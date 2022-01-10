import 'package:dev_cleaner/app/cubit/process_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/app.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

class TerminalWindow extends StatefulWidget {
  final ColorScheme colorScheme;
  final Color containerColor;

  const TerminalWindow({
    required this.colorScheme,
    required this.containerColor,
    Key? key,
  }) : super(key: key);

  @override
  _TerminalWindowState createState() => _TerminalWindowState();
}

class _TerminalWindowState extends State<TerminalWindow> {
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
      backgroundColor: widget.colorScheme.background,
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
                    Expanded(
                      child: ListView.builder(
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
                    RawKeyboardListener(
                      onKey: (event) {
                        // Only taking key down event into consideration
                        // if (event.runtimeType == RawKeyDownEvent) {
                        //   if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                        //     if (terminalHistoryIndex > 0) {
                        //       terminalHistoryIndex -= 1;
                        //     }
                        //     print(
                        //         "UP - state.inputs[terminalHistoryIndex]: ${state
                        //             .inputs[terminalHistoryIndex]}");
                        //     setState(() {
                        //       terminalController.value =
                        //           terminalController.value.copyWith(
                        //               text: 'ber', selection:
                        //           TextSelection.collapsed(offset: 2)
                        //
                        //           );
                        //       print("selection is 4{")
                        //
                        //       // terminalController.text = 'bernardo';
                        //       // terminalController.selection =
                        //       //     TextSelection.fromPosition(TextPosition(
                        //       //         offset: 2));
                        //
                        //       // terminalController.value = TextEditingValue(
                        //       //   text: 'bernardo',
                        //       //   selection: TextSelection.collapsed(offset: 1),
                        //       // );
                        //     });
                        //     // }
                        //   } else if (event.logicalKey ==
                        //       LogicalKeyboardKey.arrowDown) {
                        //     setState(() {
                        //       if (terminalHistoryIndex <
                        //           state.inputs.length - 1) {
                        //         terminalHistoryIndex += 1;
                        //         print(
                        //             "state.inputs[terminalHistoryIndex]: ${state
                        //                 .inputs[terminalHistoryIndex]}");
                        //         terminalController.text =
                        //         state.inputs[terminalHistoryIndex];
                        //         // Move cursor to the end.
                        //         terminalController.selection =
                        //             TextSelection.fromPosition(TextPosition(
                        //                 offset: terminalController.text.length));
                        //       } else {
                        //         terminalController.text = '';
                        //       }
                        //     });
                        //   }
                        // }
                      },
                      focusNode: rawFocusNode,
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
                            PhosphorIcons.caretRight,
                            size: 16,
                          ),
                          // suffixIcon: state.isRunning ? _CircularLoading() : null,
                          hintStyle: GoogleFonts.jetBrainsMono(
                            fontSize: 13,
                            color: Color(0xffc7c7c7),
                            fontWeight: FontWeight.w300,
                          ),
                          enabledBorder: InputBorder.none,
                          border: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 13,
                          color: Color(0xffc7c7c7),
                          fontWeight: FontWeight.w300,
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
        return Theme.of(context).colorScheme.secondaryContainer;
      case TerminalLineType.output:
        return Theme.of(context).colorScheme.onBackground.withOpacity(0.8);
      case TerminalLineType.error:
        return Theme.of(context).colorScheme.errorContainer;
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
