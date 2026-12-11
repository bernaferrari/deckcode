import 'project_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../app/settings_provider.dart';
import '../projects/projects_provider.dart';
import '../settings/settings_screen.dart';
import '../terminal/terminal_provider.dart';
import '../theme/app_type.dart';
import '../theme/deck_icons.dart';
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
    builder: (ctx) => FutureBuilder<void>(
      future: detection,
      builder: (_, snapshot) => ProjectAgentDialog(
        project: Project(path),
        settings: snapshot.connectionState == ConnectionState.done
            ? ref.read(settingsProvider)
            : null,
      ),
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

/// One sample hand. Inspecting the sample never changes the real selection.
class PracticeHand extends ConsumerStatefulWidget {
  const PracticeHand({super.key});
  @override
  ConsumerState<PracticeHand> createState() => _PracticeHandState();
}

class _PracticeHandState extends ConsumerState<PracticeHand> {
  int? _pinned;
  int? _hover;
  static const _steps = [
    'Read the sample diff to find the changed delivery rule.',
    'Include carts worth exactly \$50 in free delivery.',
    'Test just below, at and just above the threshold.',
  ];
  @override
  Widget build(BuildContext context) {
    final index = _hover ?? _pinned;
    final table = ref.read(cardTableControllerProvider);
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 680,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'PRACTICE HAND',
                style: AppType.mono(
                  size: 12,
                  letterSpacing: 2,
                  color: CardVisuals.gold,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Someone broke checkout.',
                style: AppType.serif(
                  size: 39,
                  letterSpacing: -1,
                  color: CardVisuals.chalk,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                r'Free delivery starts at $50. Why does a $50 cart still pay $5?',
                style: AppType.sans(size: 17, color: CardVisuals.chalk),
              ),
              const SizedBox(height: 38),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, card)
                      in CardTableNotifier.checkoutCards.indexed)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        9,
                        i == 1 ? 0 : 12,
                        9,
                        i == 1 ? 12 : 0,
                      ),
                      child: Transform.rotate(
                        angle: (i - 1) * .085,
                        child: PlayingCard(
                          card: card,
                          isHovered: index == i,
                          onHover: () => setState(() => _hover = i),
                          onHoverExit: () {
                            if (_hover == i) setState(() => _hover = null);
                          },
                          onTap: () =>
                              setState(() => _pinned = _pinned == i ? null : i),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Semantics(
                liveRegion: true,
                child: Text(
                  index == null
                      ? 'Read the diff, fix the bug and check the result.'
                      : _steps[index],
                  style: AppType.sans(size: 15, color: CardVisuals.chalk),
                ),
              ),
              const SizedBox(height: 22),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: CardVisuals.stock,
                      foregroundColor: CardVisuals.inkBlack,
                      minimumSize: const Size(202, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const DeckIcon(DeckGlyph.play, size: 16),
                    onPressed: table.playCheckout,
                    label: Text(
                      'Play checkout demo',
                      style: AppType.sans(size: 15, weight: FontWeight.w600),
                    ),
                  ),
                  OpenProjectButton(onPressed: () => openPracticeProject(ref)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    'The demo runs locally without changing files.',
                    style: AppType.sans(
                      size: 13,
                      color: CardVisuals.chalkMuted,
                    ),
                  ),
                  TextButton(
                    onPressed: table.dismissPractice,
                    child: Text(
                      'Skip demo',
                      style: AppType.sans(size: 14, color: CardVisuals.chalk),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
