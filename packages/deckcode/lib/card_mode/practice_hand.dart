import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../app/settings_provider.dart';
import '../projects/projects_provider.dart';
import '../settings/settings_screen.dart';
import '../terminal/terminal_provider.dart';
import '../theme/app_type.dart';
import 'card_visuals.dart';
import 'playing_card.dart';
import 'table_provider.dart';

Future<void> openPracticeProject(WidgetRef ref) async {
  final context = ref.context;
  final path = await getDirectoryPath(confirmButtonText: 'Open');
  if (!context.mounted || path == null) return;
  await _chooseProjectAgent(ref, path);
}

Future<void> _chooseProjectAgent(WidgetRef ref, String path) async {
  final context = ref.context;
  // Opening the folder replaces this widget. Finish choosing the agent
  // before switching workspaces so the dialog survives detection.
  final settings = ref.read(settingsProvider.notifier);
  final detection = settings.checkInstalled();
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text('Play in ${Project(path).name}'),
      children: [
        FutureBuilder<void>(
          future: detection,
          builder: (_, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            final data = ref.read(settingsProvider);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final agent in data.agents.where(
                  (a) =>
                      data.installed[a.id] == true ||
                      (!a.isKnown && a.isEnabled),
                ))
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, agent.id),
                    child: Text('Use ${agent.name}'),
                  ),
              ],
            );
          },
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'settings'),
          child: const Text('Set up another agent…'),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'demo'),
          child: const Text('Keep the demo agent'),
        ),
      ],
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice == 'settings') {
    await showSettingsDialog(context);
    if (context.mounted) await _chooseProjectAgent(ref, path);
    return;
  }
  if (choice != 'demo') await settings.toggleAgent(choice, true);
  if (!context.mounted) return;
  ref.read(projectsProvider.notifier).add(path);
  final terminal = ref.read(terminalProvider.notifier);
  await terminal.createSession('New session', workingDirectory: path);
  if (context.mounted) {
    ref.read(cardTableControllerProvider).selectAgent(choice);
  } else {
    terminal.selectAgent(terminal.activeSession.id, choice);
  }
}

class PracticeHand extends ConsumerWidget {
  const PracticeHand({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'PRACTICE HAND    /    SIMULATED',
        style: AppType.mono(size: 11, color: CardVisuals.gold),
      ),
      const SizedBox(height: 10),
      Text(
        'Someone broke checkout.',
        style: AppType.serif(size: 32, color: CardVisuals.chalk),
      ),
      const SizedBox(height: 6),
      Text(
        r'Free delivery starts at $50. A $50 cart still pays $5.',
        style: AppType.sans(size: 15, color: CardVisuals.chalk),
      ),
      const SizedBox(height: 26),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, card) in CardTableNotifier.checkoutCards.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: Transform.rotate(
                angle: (i - 1) * .06,
                child: Tooltip(
                  message: card.prompt,
                  child: PlayingCard(
                    card: card,
                    onTap: () {
                      final table = ref.read(cardTableControllerProvider);
                      table.pullCard(card);
                      table.toggleCardSelection(card.id);
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 24),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: CardVisuals.stock,
              foregroundColor: CardVisuals.inkBlack,
            ),
            onPressed: () {
              ref.read(cardTableControllerProvider).playCheckout();
            },
            child: const Text('Play checkout demo'),
          ),
          const SizedBox(width: 12),
          TextButton(
            onPressed: () => openPracticeProject(ref),
            child: Text(
              'Open your project',
              style: AppType.sans(size: 14, color: CardVisuals.chalk),
            ),
          ),
          TextButton(
            onPressed: () =>
                ref.read(cardTableControllerProvider).dismissPractice(),
            child: Text(
              'Skip demo',
              style: AppType.sans(size: 13, color: CardVisuals.chalk),
            ),
          ),
        ],
      ),
    ],
  );
}
