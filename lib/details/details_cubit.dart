import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:dev_cleaner/data/notification_model.dart';

import '../data/action_model.dart';
import '../data/action_type.dart';
import '../data/item_model.dart';
import '../tailwind_colors.dart';

class DetailsCubit extends Cubit<ItemModel?> {
  late final ItemModel data;

  DetailsCubit() : super(null) {
    debugData();
  }

  Future<void> debugData() async {
    data = ItemModel(
      name: 'Firebase Action',
      actions: [
        ActionModel(type: ActionType.sh, value: 'firebase deploy'),
        ActionModel(type: ActionType.delay, value: '20'),
      ],
      color: AppColorsEnum.red,
      notification:
          NotificationModel(alert: true, isEnabled: true, sound: true),
    );
    emit(data);
  }
}
