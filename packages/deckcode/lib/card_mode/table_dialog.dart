import 'package:material_ui/material_ui.dart';
import '../theme/app_type.dart';
import 'card_visuals.dart';

/// Keeps long lists scrollable while the title and actions stay in reach.
class TableDialog extends StatelessWidget {
  final Widget title;
  final Widget content;
  final List<Widget> actions;
  const TableDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        dividerColor: CardVisuals.rule,
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: CardVisuals.gold),
        ),
        chipTheme: theme.chipTheme.copyWith(
          backgroundColor: CardVisuals.panelEdge,
          side: BorderSide.none,
          labelStyle: AppType.sans(size: 13, color: CardVisuals.chalk),
        ),
      ),
      child: AlertDialog(
        backgroundColor: CardVisuals.panel,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: CardVisuals.panelEdge),
        ),
        titleTextStyle: AppType.serif(size: 24, color: CardVisuals.chalk),
        contentTextStyle: AppType.sans(size: 14, color: CardVisuals.chalk),
        title: title,
        content: content,
        actions: actions,
      ),
    );
  }
}
