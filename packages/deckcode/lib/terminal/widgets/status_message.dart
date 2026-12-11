import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/deck_icons.dart';

import '../models/chat_message.dart' show StatusType;

class EphemeralStatusWidget extends StatelessWidget {
  final String text;
  final StatusType type;

  const EphemeralStatusWidget({
    super.key,
    required this.text,
    this.type = StatusType.info,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Color color;
    DeckGlyph icon;

    switch (type) {
      case StatusType.error:
        color = Colors.red;
        icon = DeckGlyph.alert;
      case StatusType.success:
        color = Colors.green;
        icon = DeckGlyph.check;
      case StatusType.warning:
        color = Colors.orange;
        icon = DeckGlyph.alert;
      case StatusType.info:
        color = colorScheme.primary;
        icon = DeckGlyph.info;
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              builder: (context, t, child) =>
                  Transform.scale(scale: t, child: child),
              child: DeckIcon(
                icon,
                size: 16,
                color: color.withValues(alpha: 0.9),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: 'PlexSans',
                  fontSize: 13,
                  color: colorScheme.onSurface.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
