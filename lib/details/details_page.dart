import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/process_cubit.dart';
import 'package:dev_cleaner/details/terminal_panel.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/app.dart';
import '../app/cubit/detail_cubit.dart';
import '../data/action_type.dart';
import '../data/item_model.dart';
import 'actions_panel.dart';

class DetailsPage extends StatefulWidget {
  const DetailsPage({Key? key}) : super(key: key);

  @override
  _DetailsPageState createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DetailCubit, ItemModel?>(builder: (context, state) {
      if (state == null) {
        return const SizedBox();
      }

      final tailwindColor = state.color;

      final colorScheme = ColorScheme.fromSeed(
        seedColor: appColorsMap[tailwindColor]![500]!,
        brightness: Theme.of(context).brightness,
      ).copyWith(
        background: Color.alphaBlend(
            appColorsMap[AppColorsEnum.gray]![900]!.withOpacity(0.90),
            appColorsMap[tailwindColor]![900]!),
      );
      final containerColor = (colorScheme.brightness == Brightness.dark)
          ? colorScheme.secondaryContainer.withOpacity(0.07)
          : Color.alphaBlend(
              Colors.black.withOpacity(0.85), colorScheme.secondaryContainer);

      // final plusBackgroundColor = (colorScheme.brightness == Brightness.dark)
      //     ? colorScheme.onBackground.withOpacity(0.75)
      //     : colorScheme.background.withOpacity(0.75);

      return Theme(
        data: getFlexThemeData(
          Theme.of(context).brightness,
          colorScheme: colorScheme,
          textTheme: Theme.of(context).textTheme,
        ),
        child: Row(
          children: [
            Expanded(
              child: Scaffold(
                backgroundColor: colorScheme.background,
                appBar: AppBar(
                  title: Text(
                    state.name,
                    style: TextStyle(
                      color: colorScheme.onBackground,
                    ),
                  ),
                  leading: BackButton(
                    onPressed: () {
                      Beamer.of(context).popRoute();
                    },
                  ),
                  backgroundColor: colorScheme.background,
                  actions: [],
                  elevation: 0,
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(36),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        elevation: 0,
                        backgroundColor:
                            colorScheme.onBackground.withOpacity(0.07),
                        primary: colorScheme.onBackground,
                        minimumSize: Size(32, 32),
                      ),
                      onPressed: () {},
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            PhosphorIcons.folderBold,
                            color: colorScheme.onBackground,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'codelessly/firebase',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall!
                                  .copyWith(
                                    color: colorScheme.onBackground,
                                    fontWeight: FontWeight.w400,
                                    fontSize: 14,
                                  ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                floatingActionButton: FloatingActionButton(
                  // shape: RoundedRectangleBorder(
                  //   borderRadius: BorderRadius.circular(16),
                  // ),
                  onPressed: () {
                    if (context.read<ProcessCubit>().state.isRunning == true) {
                      context.read<ProcessCubit>().stopRunning();
                      return;
                    }

                    for (int i = 0; i < state.actions.length; i++) {
                      final action = state.actions[i];
                      if (action.type == ActionType.sh) {
                        context.read<ProcessCubit>().sendCommand(action.value);
                      }
                    }
                  },
                  backgroundColor: colorScheme.primaryContainer,
                  child: BlocBuilder<ProcessCubit, ProcessItem?>(
                      builder: (context, state) {
                    if (state?.isRunning == true) {
                      return Icon(
                        PhosphorIcons.stopFill,
                        color: colorScheme.onPrimaryContainer,
                      );
                    } else {
                      return Icon(
                        PhosphorIcons.playFill,
                        color: colorScheme.onPrimaryContainer,
                      );
                    }
                  }),
                ),
                body: Center(
                  child: ActionsPanel(
                    colorScheme: colorScheme,
                    containerColor: containerColor,
                    state: state,
                  ),
                ),
              ),
            ),
            Expanded(
              child: TerminalWindow(
                colorScheme: colorScheme,
                containerColor: containerColor,
              ),
            ),
          ],
        ),
      );
    });
  }
}
