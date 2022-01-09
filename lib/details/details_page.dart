import 'package:dev_cleaner/app/cubit/process_cubit.dart';
import 'package:dev_cleaner/details/widgets/action_icon.dart';
import 'package:dev_cleaner/row_column_spacer.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/app.dart';
import '../app/cubit/data_cubit.dart';
import '../crud_action_page.dart';
import '../data/action_model.dart';
import '../data/action_type.dart';
import '../data/item_model.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

class DetailsPage extends StatefulWidget {
  const DetailsPage({Key? key}) : super(key: key);

  @override
  _DetailsPageState createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DataCubit, ItemModel?>(builder: (context, state) {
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
        data: getFlexThemeData(Theme.of(context).brightness,
            colorScheme: colorScheme, textTheme: Theme.of(context).textTheme),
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
                        context.read<ProcessCubit>().sendCommand();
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
                  child: ActionsWindow(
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

class ActionsWindow extends StatelessWidget {
  final ColorScheme colorScheme;
  final Color containerColor;
  final ItemModel state;

  const ActionsWindow({
    required this.colorScheme,
    required this.containerColor,
    required this.state,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: ScrollController(),
      padding: const EdgeInsets.only(
        left: 32,
        right: 32,
        top: 16,
        bottom: 86,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // First part
          Container(
            padding: EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(defaultBorderRadius),
                topRight: Radius.circular(defaultBorderRadius),
                bottomLeft: Radius.circular(defaultBorderRadius),
                // bottomRight: Radius.circular(16),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: spaceColumn(
                16,
                [
                  for (int i = 0; i < state.actions.length; i++)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        // shape: RoundedRectangleBorder(
                        //   borderRadius: BorderRadius.circular(16),
                        // ),
                        primary: colorScheme.primary,
                        backgroundColor: containerColor.withOpacity(0.1),
                        side: BorderSide
                            .none, //BorderSide(width: 0, color: colorScheme.onPrimaryContainer)
                        // backgroundColor: colorScheme
                        //     .secondaryContainer
                        //     .withOpacity(0.14)
                        // backgroundColor: appColorsMap[
                        //     getColorNameFromActionType(
                        //         state.actions[i].type)]![500],
                      ),
                      onPressed: () =>
                          showAddEditDialog(context, state.actions[i], i),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Row(
                          children: [
                            ActionIcon(type: state.actions[i].type),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                state.actions[i].value,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.jetBrainsMono(
                                  fontSize: 14,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  DottedBorder(
                    borderType: BorderType.RRect,
                    color: colorScheme.secondaryContainer,
                    radius: Radius.circular(defaultBorderRadius),
                    strokeCap: StrokeCap.round,
                    padding: EdgeInsets.zero,
                    dashPattern: [8, 8],
                    child: TextButton(
                      style: TextButton.styleFrom(
                        primary: colorScheme.onBackground,
                        padding: EdgeInsets.zero,
                        elevation: 0,
                        backgroundColor: Colors.transparent,
                        // (Theme.of(context).brightness ==
                        //         Brightness.dark)
                        //     ? colorScheme.background
                        //     : colorScheme.onSurface,
                        // shape: RoundedRectangleBorder(
                        //   borderRadius: BorderRadius.circular(16),
                        // ),
                      ),
                      onPressed: () => showAddEditDialog(context),
                      child: SizedBox(
                        width: double.infinity,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Container(
                              // padding: EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                  // color: (Theme.of(context).brightness ==
                                  //         Brightness.dark)
                                  //     ? colorScheme.secondaryContainer
                                  //     : colorScheme.secondaryContainer,
                                  // borderRadius: BorderRadius.circular(12),
                                  ),
                              child: Icon(
                                PhosphorIcons.plus,
                                size: 16,
                                color: colorScheme.secondaryContainer,
                                // color: (Theme.of(context).brightness ==
                                //         Brightness.dark)
                                //     ? colorScheme.onSecondaryContainer
                                //     : colorScheme.onBackground,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Second part
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The top right curve.
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: containerColor,
                  ),
                  foregroundDecoration: BoxDecoration(
                    color: colorScheme.background,
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(defaultBorderRadius),
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: containerColor,
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(defaultBorderRadius),
                      bottomRight: Radius.circular(defaultBorderRadius),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            elevation: 0,
                            primary: colorScheme.onBackground.withOpacity(0.75),
                          ),
                          onPressed: () {},
                          child: Icon(
                            PhosphorIcons.speakerSlash,
                            size: 16,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            elevation: 0,
                            primary: colorScheme.onBackground.withOpacity(0.75),
                          ),
                          onPressed: () async {
                            flutterLocalNotificationsPlugin
                                .resolvePlatformSpecificImplementation<
                                    MacOSFlutterLocalNotificationsPlugin>()
                                ?.requestPermissions(
                                  alert: true,
                                  badge: true,
                                  sound: true,
                                );

                            const MacOSNotificationDetails
                                macOSNotificationDetails =
                                MacOSNotificationDetails(
                              presentSound: true,
                              presentAlert: true,
                              presentBadge: true,
                            );

                            await flutterLocalNotificationsPlugin.show(
                              1,
                              '[SUCCESS] ${state.name}',
                              '',
                              NotificationDetails(
                                  macOS: macOSNotificationDetails),
                            );
                          },
                          child: Icon(
                            PhosphorIcons.notification,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  void showAddEditDialog(
    BuildContext context, [
    ActionModel? model,
    int? index,
  ]) {
    showGeneralDialog(
      context: context,
      useRootNavigator: true,
      transitionBuilder: (context, a1, a2, widget) {
        final curve = Curves.easeInOut;
        final tween = Tween(
          begin: Offset(0.5, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: curve));

        return SlideTransition(
          position: a1.drive(tween),
          child: Opacity(
            opacity: a1.value,
            child: CRUDActionPage(model: model, index: index),
          ),
        );
      },
      transitionDuration: Duration(milliseconds: 300),
      barrierDismissible: true,
      barrierLabel: '',
      pageBuilder: (BuildContext context, Animation<double> animation,
              Animation<double> secondaryAnimation) =>
          Container(width: 500, height: 500, color: Colors.red),
    );
  }
}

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

  @override
  void dispose() {
    terminalController.dispose();
    terminalFocusNode.dispose();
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
          child: BlocBuilder<ProcessCubit, ProcessItem>(
            builder: (context, state) {
              return Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: state.output.length,
                      itemBuilder: (context, index) {
                        return Text(
                          state.output[index],
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 13,
                            color: Color(0xffc7c7c7),
                            fontWeight: FontWeight.w300,
                          ),
                        );
                      },
                    ),
                  ),
                  TextFormField(
                    controller: terminalController,
                    textAlignVertical: TextAlignVertical.center,
                    focusNode: terminalFocusNode,
                    onFieldSubmitted: (value) {
                      context.read<ProcessCubit>().sendCommand(value);
                      terminalController.clear();
                      terminalFocusNode.requestFocus();
                    },
                    decoration: InputDecoration(
                      prefixIcon: Icon(
                        PhosphorIcons.caretRight,
                        size: 16,
                      ),
                      suffixIcon:
                          state.isRunning ? LoadingCancelButton() : null,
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
                  )
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class LoadingCancelButton extends StatefulWidget {
  const LoadingCancelButton({Key? key}) : super(key: key);

  @override
  _LoadingCancelButtonState createState() => _LoadingCancelButtonState();
}

class _LoadingCancelButtonState extends State<LoadingCancelButton> {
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
