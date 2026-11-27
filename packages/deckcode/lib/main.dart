import 'package:deckcode/tailwind_colors.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'data/action_type.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const App());
}

AppColorsEnum getColorNameFromActionType(ActionType type) {
  switch (type) {
    case ActionType.sh:
      return AppColorsEnum.gray;
    // case ActionType.notification:
    //   return AppColorsEnum.red;
    case ActionType.rm:
      return AppColorsEnum.rose;
    case ActionType.delay:
      return AppColorsEnum.blue;
    case ActionType.rename:
      return AppColorsEnum.green;
    case ActionType.cd:
      return AppColorsEnum.purple;
    // case ActionType.sound:
    //   return AppColorsEnum.purple;
    // case ActionType.clipboard:
    //   return AppColorsEnum.yellow;
  }
}
