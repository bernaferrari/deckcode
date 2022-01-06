import 'dart:async';

import 'package:bloc/bloc.dart';

import '../tailwind_colors.dart';
import 'action_model.dart';
import 'action_type.dart';
import 'item_model.dart';

class DataCubit extends Cubit<ItemModel?> {
  late final ItemModel data;

  // late final StreamSubscription<FullData> _currentEntries;

  DataCubit() : super(null) {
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

    data = ItemModel(
      name: 'Firebase Action',
      actions: [
        ActionModel(type: ActionType.sh, value: 'firebase deploy'),
        ActionModel(type: ActionType.delay, value: '20'),
      ],
      colorName: AppColorsEnum.red,
    );
    emit(data);
  }
}
