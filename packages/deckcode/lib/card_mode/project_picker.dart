import 'package:material_ui/material_ui.dart';
import '../app/settings_provider.dart';
import '../projects/projects_provider.dart';
import '../theme/agent_mark.dart';
import '../theme/app_type.dart';
import '../theme/deck_icons.dart';
import 'card_visuals.dart';
import 'table_dialog.dart';

class OpenProjectButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool compact;
  const OpenProjectButton({
    super.key,
    required this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: DeckIcon(DeckGlyph.folder, size: compact ? 16 : 19),
    label: Text(
      'Open Project…',
      style: AppType.sans(
        size: compact ? 13 : 15,
        weight: FontWeight.w600,
        color: CardVisuals.chalk,
      ),
    ),
    style: OutlinedButton.styleFrom(
      foregroundColor: CardVisuals.chalk,
      backgroundColor: CardVisuals.chalk.withValues(alpha: .045),
      side: BorderSide(color: CardVisuals.chalk.withValues(alpha: .35)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? 7 : 10),
      ),
      padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 21),
      minimumSize: Size(0, compact ? 36 : 46),
    ),
  );
}

class ProjectAgentDialog extends StatelessWidget {
  final Project project;
  final SettingsState? settings;
  const ProjectAgentDialog({
    super.key,
    required this.project,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final agents = settings?.agents
        .where(
          (a) =>
              a.id != 'demo' &&
              a.id != 'local' &&
              (settings!.installed[a.id] == true ||
                  (!a.isKnown && a.isEnabled)),
        )
        .toList();
    Widget choice(String id, String name, Widget icon, {String? detail}) =>
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          leading: icon,
          title: Text(
            name,
            style: AppType.sans(
              size: 15,
              weight: FontWeight.w600,
              color: CardVisuals.chalk,
            ),
          ),
          subtitle: detail == null
              ? null
              : Text(
                  detail,
                  style: AppType.sans(size: 13, color: CardVisuals.chalkMuted),
                ),
          trailing: DeckIcon(
            DeckGlyph.chevronRight,
            size: 16,
            color: CardVisuals.chalkFaint,
          ),
          onTap: () => Navigator.pop(context, id),
        );
    return TableDialog(
      title: const Text('Choose an agent'),
      content: SizedBox(
        width: 400,
        child: ListView(
          shrinkWrap: true,
          children: [
            Row(
              children: [
                DeckIcon(DeckGlyph.folder, size: 18, color: CardVisuals.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Tooltip(
                    message: project.shortPath,
                    child: Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.mono(size: 14, color: CardVisuals.gold),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 28),
            if (agents == null)
              const LinearProgressIndicator()
            else if (agents.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'No coding agent detected. Set one up or explore with the demo agent.',
                  style: AppType.sans(size: 14, color: CardVisuals.chalkMuted),
                ),
              )
            else
              for (final agent in agents)
                choice(
                  agent.id,
                  agent.name,
                  AgentMark(id: agent.id, name: agent.name, size: 28),
                ),
            choice(
              'settings',
              'Set up an agent…',
              const SizedBox.square(
                dimension: 28,
                child: Center(
                  child: DeckIcon(
                    DeckGlyph.plus,
                    size: 20,
                    color: CardVisuals.chalk,
                  ),
                ),
              ),
            ),
            const Divider(height: 22),
            choice(
              'demo',
              'Demo agent',
              const AgentMark(id: 'demo', name: 'Demo', size: 28),
              detail: 'Simulated replies. No files change.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
