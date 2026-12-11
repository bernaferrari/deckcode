import 'session_workspace.dart';
import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';

@RoutePage(name: 'TerminalRoute')
class TerminalPanel extends ConsumerWidget {
  final Color containerColor;
  const TerminalPanel({super.key, required this.containerColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CardModeScreen(key: ValueKey(ref.watch(activeWorkspaceProvider)));
  }
}
