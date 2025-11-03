import 'package:dev_cleaner/app/cubit/detail_cubit.dart';
import 'package:dev_cleaner/details/widgets/action_icon.dart';
import 'package:dev_cleaner/row_column_spacer.dart';
import 'package:dev_cleaner/widgets/empty_state.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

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
    // Show empty state if no actions
    if (state.actions.isEmpty) {
      return Center(
        child: EmptyActionsState(
          onAddAction: () => showAddEditDialog(context),
        ),
      );
    }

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
                        foregroundColor: colorScheme.primary, elevation: 0,
                        padding: EdgeInsets.zero,
                        // backgroundColor: containerColor.withValues(alpha: 0.1),
                        // side: BorderSide
                        //     .none,
                        side: BorderSide(
                          color: colorScheme.primary,
                          width: 1,
                        ),

                        //BorderSide(width: 0, color: colorScheme.onPrimaryContainer)
                        // backgroundColor: colorScheme
                        //     .secondaryContainer
                        //     .withValues(alpha: 0.14)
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
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  DottedBorder(
                    options: RoundedRectDottedBorderOptions(
                      radius: Radius.circular(defaultBorderRadius),
                      color: colorScheme.primary,
                      strokeCap: StrokeCap.round,
                      padding: EdgeInsets.zero,
                      dashPattern: [8, 8],
                    ),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: colorScheme.primary,
                        padding: EdgeInsets.all(12),
                        elevation: 0,
                        backgroundColor: Colors.transparent,
                      ),
                      onPressed: () => showAddEditDialog(context),
                      child: Center(
                        child: Icon(PhosphorIcons.plus(PhosphorIconsStyle.regular), size: 16),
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
                    color: colorScheme.surface,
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
                            foregroundColor:
                                colorScheme.onSurface.withValues(alpha: 0.75),
                            padding: EdgeInsets.zero,
                            elevation: 0,
                          ),
                          onPressed: () {},
                          child: Icon(
                            PhosphorIcons.speakerSlash(PhosphorIconsStyle.regular),
                            size: 16,
                            color: colorScheme.secondary,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                colorScheme.onSurface.withValues(alpha: 0.75),
                            padding: EdgeInsets.zero,
                            elevation: 0,
                            backgroundColor: state.notification.isEnabled
                                ? colorScheme.primaryContainer
                                : null,
                          ),
                          onPressed: () async {
                            context.read<DetailCubit>().toggleNotification();

                            flutterLocalNotificationsPlugin
                                .resolvePlatformSpecificImplementation<
                                    MacOSFlutterLocalNotificationsPlugin>()
                                ?.requestPermissions(
                                    alert: true, badge: true, sound: true);

                            const DarwinNotificationDetails
                                macOSNotificationDetails =
                                DarwinNotificationDetails(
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
                            PhosphorIcons.notification(PhosphorIconsStyle.regular),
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
