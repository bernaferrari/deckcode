import 'package:dev_cleaner/app/cubit/detail_cubit.dart';
import 'package:dev_cleaner/details/widgets/action_icon.dart';
import 'package:dev_cleaner/row_column_spacer.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../app/app.dart';
import '../crud_action_page.dart';
import '../data/action_model.dart';
import '../data/item_model.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

class ActionsPanel extends StatelessWidget {
  final ColorScheme colorScheme;
  final Color containerColor;
  final ItemModel state;

  const ActionsPanel({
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
                            color: colorScheme.secondaryContainer,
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
                            backgroundColor: state.notification.isEnabled
                                ? colorScheme.primaryContainer
                                : null,
                            primary: colorScheme.onBackground.withOpacity(0.75),
                          ),
                          onPressed: () async {
                            context.read<DetailCubit>().toggleNotification();

                            flutterLocalNotificationsPlugin
                                .resolvePlatformSpecificImplementation<
                                    MacOSFlutterLocalNotificationsPlugin>()
                                ?.requestPermissions(
                                    alert: true, badge: true, sound: true);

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
                            color: state.notification.isEnabled
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.secondaryContainer,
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
          SizedBox(),
    );
  }
}
