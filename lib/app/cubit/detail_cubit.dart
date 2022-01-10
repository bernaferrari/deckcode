import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:dev_cleaner/data/notification_model.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../data/action_model.dart';
import '../../data/action_type.dart';
import '../../data/item_model.dart';
import '../../tailwind_colors.dart';

class DetailCubit extends Cubit<ItemModel?> {
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  DetailCubit() : super(null) {
    initData();
  }

  @override
  Future<void> close() {
    // _currentEntries.cancel();
    return super.close();
  }

  Future<void> initData() async {
    // final int userId = await db.getDefaultUser();
    // _currentEntries = db.watchWallets(userId).listen(emit);

    final data = ItemModel(
      name: 'Firebase Action',
      actions: [
        // ActionModel(type: ActionType.sh, value: 'firebase deploy'),
        // ActionModel(type: ActionType.delay, value: '20'),
        ActionModel(
            type: ActionType.sh,
            value:
                'echo "Hello, who am I talking to?" && read varname && echo "It\'s nice to meet you \$varname"'),
      ],
      color: AppColorsEnum.red,
      notification: NotificationModel(
        alert: true,
        isEnabled: true,
        sound: true,
      ),
    );
    emit(data);
  }

  void toggleNotification() {
    final updatedData = state!.copyWith(
      notification: state!.notification
          .copyWith(isEnabled: !state!.notification.isEnabled),
    );

    if (state!.notification.isEnabled == true) {
      flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    }

    emit(updatedData);
  }

  void addAction(ActionType type, String value) {
    final updatedData = state!.copyWith(actions: [
      ...state!.actions,
      ActionModel(type: ActionType.sh, value: value)
    ]);
    emit(updatedData);
  }

  void removeAction(int index) {
    final updatedData =
        state!.copyWith(actions: [...state!.actions..removeAt(index)]);
    emit(updatedData);
  }

  void set(ItemModel? item) => emit(item);
}
