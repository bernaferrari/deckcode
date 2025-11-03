import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../data/action_type.dart';
import '../../main.dart';
import '../../tailwind_colors.dart';

class ActionIcon extends StatelessWidget {
  final ActionType type;
  final double size;

  const ActionIcon({
    required this.type,
    this.size = 24,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    final AppColorsEnum colorName = getColorNameFromActionType(type);
    switch (type) {
      case ActionType.sh:
        icon = PhosphorIcons.terminal(PhosphorIconsStyle.regular);
        break;
      // case ActionType.notification:
      //   icon = PhosphorIcons.notification;
      //   break;
      case ActionType.rm:
        icon = PhosphorIcons.trash(PhosphorIconsStyle.regular);
        break;
      case ActionType.delay:
        icon = PhosphorIcons.clock(PhosphorIconsStyle.regular);
        break;
      case ActionType.rename:
        icon = PhosphorIcons.pencil(PhosphorIconsStyle.regular);
        break;
      // case ActionType.sound:
      //   icon = PhosphorIcons.speakerHigh;
      //   break;
      // case ActionType.clipboard:
      //   icon = PhosphorIcons.clipboard;
      //   break;
      case ActionType.cd:
        icon = PhosphorIcons.folder(PhosphorIconsStyle.regular);
        break;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        color: appColorsMap[colorName]![600],
      ),
      child: Icon(
        icon,
        size: size - 10,
        color: Colors.white, //tailwindColors['green']![500],
      ),
    );
  }
}
