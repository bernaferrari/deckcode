import 'dart:async';

import 'package:bloc/bloc.dart';

import '../tailwind_colors.dart';
import '../data/action_model.dart';
import '../data/action_type.dart';
import '../data/item_model.dart';

class DetailsCubit extends Cubit<ItemModel?> {
  late final ItemModel data;

  DetailsCubit() : super(null) {
    initData();
  }

  Future<void> initData() async {
    data = ItemModel(
      name: 'Firebase Action',
      actions: [
        ActionModel(type: ActionType.sh, value: 'firebase deploy'),
        ActionModel(type: ActionType.delay, value: '20'),
      ],
      color: AppColorsEnum.red,
    );
    emit(data);
  }
}
