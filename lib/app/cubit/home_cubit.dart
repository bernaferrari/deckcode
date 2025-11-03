import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/data/notification_model.dart';

import '../../data/action_model.dart';
import '../../data/action_type.dart';
import '../../data/home_group.dart';
import '../../data/item_model.dart';
import '../../tailwind_colors.dart';

class HomeCubit extends Cubit<HomeModel?> {
  HomeCubit() : super(null) {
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

    final data = HomeModel(
      name: "Bernardo Scripts",
      description:
          "Flutter is a beautiful, cross-platform framework for building natively-capable mobile apps with React Native.",
      groups: [
        HomeGroup(
          name: 'Debug',
          description: "This is used for debugging.",
          items: [
            ItemModel(
              name: 'Echo',
              actions: [
                ActionModel(
                    type: ActionType.sh,
                    value:
                        'echo "Hello, who am I talking to?" && read varname && echo "It\'s nice to meet you \$varname"'),
              ],
              color: AppColorsEnum.indigo,
              notification:
                  NotificationModel(alert: true, isEnabled: true, sound: true),
            ),
          ],
        ),
        HomeGroup(
          name: 'Codelessly - Flutter',
          description:
              "Flutter is a beautiful, cross-platform framework for building natively-capable mobile apps with React Native.",
          items: [
            ItemModel(
              name: 'Firebase Action',
              actions: [
                ActionModel(type: ActionType.sh, value: 'firebase deploy'),
              ],
              color: AppColorsEnum.red,
              notification:
                  NotificationModel(alert: true, isEnabled: true, sound: true),
            ),
          ],
        ),
        HomeGroup(
          name: 'Codelessly - Web SDK',
          description:
              "Flutter is a beautiful, cross-platform framework for building natively-capable mobile apps with React Native.",
          items: [
            ItemModel(
              name: 'Build All',
              actions: [
                ActionModel(type: ActionType.sh, value: 'yarn dev'),
                ActionModel(type: ActionType.cd, value: 'web_sdk'),
                ActionModel(type: ActionType.sh, value: 'yarn build'),
              ],
              color: AppColorsEnum.orange,
              notification: NotificationModel(
                alert: true,
                isEnabled: true,
                sound: true,
              ),
            ),
            ItemModel(
              name: 'Build SDK',
              actions: [
                // ActionModel(type: ActionType.sh, value: 'firebase deploy'),
                // ActionModel(type: ActionType.delay, value: '20'),
                ActionModel(
                    type: ActionType.sh,
                    value:
                        'echo "Hello, who am I talking to?" && read varname && echo "It\'s nice to meet you \$varname"'),
              ],
              color: AppColorsEnum.slate,
              notification: NotificationModel(
                alert: true,
                isEnabled: true,
                sound: true,
              ),
            ),
            ItemModel(
              name: 'Build Next',
              actions: [
                // ActionModel(type: ActionType.sh, value: 'firebase deploy'),
                // ActionModel(type: ActionType.delay, value: '20'),
                ActionModel(
                    type: ActionType.sh,
                    value:
                        'echo "Hello, who am I talking to?" && read varname && echo "It\'s nice to meet you \$varname"'),
              ],
              color: AppColorsEnum.pink,
              notification: NotificationModel(
                alert: true,
                isEnabled: true,
                sound: true,
              ),
            ),
            ItemModel(
              name: 'Upgrade all',
              actions: [
                // ActionModel(type: ActionType.sh, value: 'firebase deploy'),
                // ActionModel(type: ActionType.delay, value: '20'),
                ActionModel(
                    type: ActionType.sh,
                    value:
                        'echo "Hello, who am I talking to?" && read varname && echo "It\'s nice to meet you \$varname"'),
              ],
              color: AppColorsEnum.rose,
              notification: NotificationModel(
                alert: true,
                isEnabled: true,
                sound: true,
              ),
            ),
          ],
        ),
      ],
    );
    emit(data);
  }

  /// Add a new group to the current state
  void addGroup(HomeGroup group) {
    final currentState = state;
    if (currentState == null) return;

    final updatedGroups = [...currentState.groups, group];
    final newState = HomeModel(
      name: currentState.name,
      description: currentState.description,
      groups: updatedGroups,
    );
    emit(newState);
  }
}
