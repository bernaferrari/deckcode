import 'updates.dart';
import '../card_mode/table_dialog.dart';
import 'package:deckcode/services/settings_service.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:deckcode/card_mode/playing_card.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:material_ui/material_ui.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/app/settings_provider.dart';
import 'package:deckcode/app/layout_provider.dart';
import 'package:acp_client/acp_client.dart';
import 'package:deckcode/settings/registry_browser.dart';
import 'package:deckcode/theme/agent_mark.dart';
import 'package:deckcode/theme/deck_icons.dart';

/// Opens settings over the current screen, as a dialog.
Future<void> showSettingsDialog(BuildContext context) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close settings',
    barrierColor: Colors.black.withValues(alpha: 0.5),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) => const _SettingsDialog(),
    transitionBuilder: (context, a, _, child) {
      final t = Curves.easeOutCubic.transform(a.value);
      return Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.97 + 0.03 * t, child: child),
      );
    },
  );
}

class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Material(
            color: colorScheme.surfaceContainerLow,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CardVisuals.dialogRadius),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: const SettingsScreen(inDialog: true),
          ),
        ),
      ),
    );
  }
}

enum _Section { agents, appearance, updates }

@RoutePage(name: 'SettingsRoute')
class SettingsScreen extends ConsumerStatefulWidget {
  final bool inDialog;
  const SettingsScreen({super.key, this.inDialog = false});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  _Section _section = _Section.agents;

  @override
  void initState() {
    super.initState();
    ref.read(settingsProvider.notifier).checkInstalled();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final colorScheme = Theme.of(context).colorScheme;

    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sections, as in a desktop preferences window.
        Container(
          width: 196,
          color: colorScheme.surfaceContainerLowest,
          padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
                child: Text(
                  'Settings',
                  style: AppType.serif(
                    size: 18,
                    weight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              _NavRow(
                glyph: DeckGlyph.cpu,
                label: 'Agents',
                selected: _section == _Section.agents,
                onTap: () => setState(() => _section = _Section.agents),
              ),
              _NavRow(
                glyph: DeckGlyph.cards,
                label: 'Appearance',
                selected: _section == _Section.appearance,
                onTap: () => setState(() => _section = _Section.appearance),
              ),
              _NavRow(
                glyph: DeckGlyph.refresh,
                label: 'Updates',
                selected: _section == _Section.updates,
                onTap: () => setState(() => _section = _Section.updates),
              ),
            ],
          ),
        ),
        VerticalDivider(width: 1, color: colorScheme.outlineVariant),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A fixed header: the section's name and its actions, with the
              // list scrolling underneath.
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 20, 14, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: switch (_section) {
                        _Section.agents => _title(
                          'Agents',
                          'Switch on the ones you use. The Demo agent and '
                              'terminal are always available.',
                          colorScheme,
                        ),
                        _Section.updates => _title(
                          'Updates',
                          'Downloads are checked against the release checksum.',
                          colorScheme,
                        ),
                        _Section.appearance => _title(
                          'Appearance',
                          'How the table looks.',
                          colorScheme,
                        ),
                      },
                    ),
                    if (_section == _Section.agents)
                      _IconButton(
                        glyph: DeckGlyph.refresh,
                        tooltip: 'Check which agents are installed',
                        onTap: () => ref
                            .read(settingsProvider.notifier)
                            .refreshAvailability(),
                      ),
                    _IconButton(
                      glyph: DeckGlyph.close,
                      tooltip: 'Close',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: settings.isLoading
                      ? _buildSkeletonLoader()
                      : ListView(
                          key: ValueKey(_section),
                          padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                          children: switch (_section) {
                            _Section.agents => _agents(settings, colorScheme),
                            _Section.updates => [const UpdatePanel()],
                            _Section.appearance => [
                              _buildColorPicker(context, ref),
                              const SizedBox(height: 26),
                              _buildCardBacks(context, ref),
                              const SizedBox(height: 26),
                              _buildSidebarChoice(context, ref),
                            ],
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (widget.inDialog) return body;
    return Scaffold(body: SafeArea(child: body));
  }

  Widget _title(String title, String? subtitle, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppType.sans(
            size: 16,
            weight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: AppType.sans(
              size: 12.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _agents(SettingsState settings, ColorScheme colorScheme) {
    final all = [...settings.knownAgents, ...settings.customAgents];
    final custom = {for (final a in settings.customAgents) a.id};
    return [
      // One tile per agent, the group rounded at its ends: no outer box
      // and no rules between rows.
      Column(
        children: [
          for (final (i, agent) in all.indexed) ...[
            if (i > 0) const SizedBox(height: 2),
            _AgentRow(
              agent: agent,
              installed: settings.installed[agent.id],
              missingCommand: settings.missingCommands[agent.id],
              first: i == 0,
              last: i == all.length - 1,
              onToggle: (on) =>
                  ref.read(settingsProvider.notifier).toggleAgent(agent.id, on),
              onDelete: custom.contains(agent.id)
                  ? () => ref
                        .read(settingsProvider.notifier)
                        .removeAgent(agent.id)
                  : null,
            ),
          ],
        ],
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          _TextAction(
            glyph: DeckGlyph.search,
            label: 'Browse the ACP registry',
            onTap: () => RegistryBrowser.show(context),
          ),
          const SizedBox(width: 8),
          _TextAction(
            glyph: DeckGlyph.plus,
            label: 'Add by command',
            onTap: () => _showAddAgentDialog(context),
          ),
        ],
      ),
    ];
  }

  Widget _buildSkeletonLoader() {
    return ListView.builder(
      padding: const EdgeInsets.all(28),
      itemCount: 5,
      itemBuilder: (context, index) {
        return _Pulse(
          child: Container(
            height: 52,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      },
    );
  }

  void _showAddAgentDialog(BuildContext context) {
    final nameController = TextEditingController();
    final commandController = TextEditingController();
    final envController = TextEditingController();

    final form = GlobalKey<FormState>();
    showDialog<void>(
      context: context,
      builder: (ctx) => TableDialog(
        title: const Text('Add by command'),
        content: SizedBox(
          width: 430,
          child: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    autofocus: true,
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter a name for the agent.'
                        : null,
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Name',
                      hintText: 'e.g., My Agent',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    validator: (v) =>
                        AgentConfig.splitCommandLine(v ?? '').isEmpty
                        ? 'Enter the command that starts the agent.'
                        : null,
                    controller: commandController,
                    decoration: InputDecoration(
                      labelText: 'Command',
                      hintText: 'e.g. npx -y my-agent --acp',
                      helperText: 'Must speak ACP over stdio',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    style: TextStyle(fontFamily: 'PlexMono'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    validator: (v) =>
                        (v ?? '')
                            .split('\n')
                            .any(
                              (line) =>
                                  line.trim().isNotEmpty &&
                                  (!line.contains('=') ||
                                      line.split('=').first.trim().isEmpty),
                            )
                        ? 'Use NAME=value on each line.'
                        : null,
                    controller: envController,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'Environment (optional)',
                      hintText: 'API_KEY=…  one per line',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    style: TextStyle(fontFamily: 'PlexMono', fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              final parts = AgentConfig.splitCommandLine(
                commandController.text,
              );
              if (nameController.text.trim().isNotEmpty && parts.isNotEmpty) {
                final env = <String, String>{
                  for (final line in envController.text.split('\n'))
                    if (line.contains('='))
                      line.substring(0, line.indexOf('=')).trim(): line
                          .substring(line.indexOf('=') + 1)
                          .trim(),
                };
                ref
                    .read(settingsProvider.notifier)
                    .addCustomAgent(
                      name: nameController.text.trim(),
                      command: parts.first,
                      args: parts.skip(1).toList(),
                      env: env,
                    );
                Navigator.of(ctx).pop();
              }
            },
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildCardBacks(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(settingsProvider).cardBack;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Card backs',
          subtitle:
              'Printed on the deck, the cards being dealt and the jokers.',
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final (i, back) in CardBack.values.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: _BackChoice(
                  back: back,
                  selected: back == selected,
                  onTap: () =>
                      ref.read(settingsProvider.notifier).setCardBack(back),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildSidebarChoice(BuildContext context, WidgetRef ref) {
    final compact = ref.watch(layoutProvider);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Expanded(
          child: _SectionHeader(
            title: 'Sidebar',
            subtitle: 'Icons only, or with your sessions listed.',
            keys: '⌘B',
          ),
        ),
        const SizedBox(width: 16),
        _Segmented(
          options: const ['Icons', 'Full'],
          selected: compact ? 0 : 1,
          onSelect: (i) => ref.read(layoutProvider.notifier).setCompact(i == 0),
        ),
      ],
    );
  }

  Widget _buildColorPicker(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(settingsProvider).selectedColorIndex;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Table cloth',
          subtitle: 'Sets the felt and the colour of every surface around it.',
        ),
        const SizedBox(height: 16),
        _ClothPreview(cloth: TableCloth.all[selected]),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final (i, cloth) in TableCloth.all.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              _ClothSwatch(
                cloth: cloth,
                selected: i == selected,
                onTap: () =>
                    ref.read(settingsProvider.notifier).setColorIndex(i),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A setting's name and what it does.
class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  /// A shortcut that does the same, shown after the subtitle.
  final String? keys;
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    this.keys,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppType.sans(
            size: 13,
            weight: FontWeight.w600,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Flexible(
              child: Text(
                subtitle,
                style: AppType.sans(size: 12, color: cs.onSurfaceVariant),
              ),
            ),
            if (keys case final k?) ...[
              const SizedBox(width: 8),
              KeyCaps(k, color: cs.onSurfaceVariant, size: 15),
            ],
          ],
        ),
      ],
    );
  }
}

/// One card back to pick: a small card printed with it, and its name.
class _BackChoice extends StatefulWidget {
  final CardBack back;
  final bool selected;
  final VoidCallback onTap;
  const _BackChoice({
    required this.back,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_BackChoice> createState() => _BackChoiceState();
}

class _BackChoiceState extends State<_BackChoice> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final on = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: cs.onSurface.withValues(
              alpha: on ? 0.07 : (_hovered ? 0.05 : 0.03),
            ),
            borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
            border: Border.all(
              width: 1.5,
              color: on
                  ? cs.onSurface.withValues(alpha: 0.7)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              AnimatedRotation(
                turns: _hovered && !on ? -0.012 : 0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutBack,
                child: Container(
                  width: 40,
                  height: 56,
                  decoration: BoxDecoration(
                    color: CardVisuals.stock,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: CardVisuals.stockEdge,
                      width: 0.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: CustomPaint(
                      painter: CardBackPainter(design: widget.back),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.back.label,
                      style: AppType.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.back.blurb,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.sans(
                        size: 11.5,
                        color: cs.onSurfaceVariant,
                      ).copyWith(height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two or three words to choose between, in one rounded track.
class _Segmented extends StatelessWidget {
  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelect;
  const _Segmented({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: cs.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, label) in options.indexed)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: i == selected
                        ? cs.onSurface.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(
                      CardVisuals.controlRadius - 2,
                    ),
                  ),
                  child: Text(
                    label,
                    style: AppType.sans(
                      size: 12.5,
                      weight: i == selected ? FontWeight.w600 : FontWeight.w400,
                      color: i == selected ? cs.onSurface : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavRow extends StatefulWidget {
  final DeckGlyph glyph;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavRow({
    required this.glyph,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_NavRow> createState() => _NavRowState();
}

class _NavRowState extends State<_NavRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          height: 32,
          margin: const EdgeInsets.only(bottom: 2),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: cs.onSurface.withValues(
              alpha: widget.selected ? 0.09 : (_hovered ? 0.045 : 0),
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              DeckIcon(
                widget.glyph,
                size: 15,
                color: widget.selected ? cs.onSurface : cs.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Text(
                widget.label,
                style: AppType.sans(
                  size: 13,
                  weight: widget.selected ? FontWeight.w600 : FontWeight.w400,
                  color: widget.selected ? cs.onSurface : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgentRow extends StatefulWidget {
  final AgentConfig agent;

  /// Whether its command was found; null until checked.
  final bool? installed;
  final String? missingCommand;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onDelete;

  /// Ends of the group: their outer corners round more.
  final bool first;
  final bool last;

  const _AgentRow({
    required this.agent,
    this.installed,
    this.missingCommand,
    required this.onToggle,
    this.onDelete,
    this.first = false,
    this.last = false,
  });

  @override
  State<_AgentRow> createState() => _AgentRowState();
}

class _AgentRowState extends State<_AgentRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final agent = widget.agent;
    const outer = Radius.circular(16);
    const inner = Radius.circular(5);
    // Switched on, a tile sits a shade brighter; hovered, brighter still.
    final fill = cs.onSurface.withValues(
      alpha: 0.045 + (agent.isEnabled ? 0.035 : 0) + (_hovered ? 0.03 : 0),
    );
    return Tooltip(
      message: agent.commandLine,
      waitDuration: const Duration(milliseconds: 700),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onToggle(!agent.isEnabled),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.vertical(
                top: widget.first ? outer : inner,
                bottom: widget.last ? outer : inner,
              ),
            ),
            child: Row(
              children: [
                AgentMark(id: agent.id, name: agent.name, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              agent.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.sans(
                                size: 13.5,
                                weight: FontWeight.w600,
                                color: cs.onSurface,
                              ),
                            ),
                          ),
                          if (widget.installed case final found?) ...[
                            const SizedBox(width: 8),
                            _InstallTag(
                              found: found,
                              command:
                                  widget.missingCommand ??
                                  SettingsService.signatureCommand(agent),
                            ),
                          ],
                        ],
                      ),
                      if (agent.description.isNotEmpty)
                        Text(
                          agent.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.sans(
                            size: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (widget.onDelete != null)
                  _IconButton(
                    glyph: DeckGlyph.trash,
                    tooltip: 'Remove',
                    onTap: widget.onDelete!,
                  ),
                const SizedBox(width: 6),
                Transform.scale(
                  scale: 0.78,
                  child: Switch(
                    value: agent.isEnabled,
                    onChanged: widget.onToggle,
                    activeThumbColor: cs.surface,
                    activeTrackColor: CardVisuals.gold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether an agent's command is on this machine: a small dot and a word,
/// with the command it looked for on hover.
class _InstallTag extends StatelessWidget {
  final bool found;
  final String command;
  const _InstallTag({required this.found, required this.command});

  static const _green = Color(0xFF7DBE8C);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = found ? _green : cs.onSurfaceVariant.withValues(alpha: 0.75);
    return Tooltip(
      message: found
          ? '`$command` is on your PATH'
          : 'No `$command` command on your PATH yet',
      waitDuration: const Duration(milliseconds: 400),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: found ? _green : null,
              border: found ? null : Border.all(color: color, width: 1.2),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            found
                ? 'Installed'
                : command == 'npx'
                ? 'Needs npx'
                : 'Not installed',
            style: AppType.sans(size: 11, color: color),
          ),
        ],
      ),
    );
  }
}

class _IconButton extends StatefulWidget {
  final DeckGlyph glyph;
  final String tooltip;
  final VoidCallback onTap;
  const _IconButton({
    required this.glyph,
    required this.tooltip,
    required this.onTap,
  });

  @override
  State<_IconButton> createState() => _IconButtonState();
}

class _IconButtonState extends State<_IconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cs.onSurface.withValues(alpha: _hovered ? 0.08 : 0),
              borderRadius: BorderRadius.circular(6),
            ),
            child: DeckIcon(
              widget.glyph,
              size: 16,
              color: _hovered ? cs.onSurface : cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _TextAction extends StatefulWidget {
  final DeckGlyph glyph;
  final String label;
  final VoidCallback onTap;
  const _TextAction({
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  @override
  State<_TextAction> createState() => _TextActionState();
}

class _TextActionState extends State<_TextAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = _hovered ? cs.onSurface : cs.onSurfaceVariant;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: cs.onSurface.withValues(alpha: _hovered ? 0.06 : 0),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DeckIcon(widget.glyph, size: 14, color: color),
              const SizedBox(width: 7),
              Text(
                widget.label,
                style: AppType.sans(
                  size: 12.5,
                  weight: FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The chosen cloth as a corner of the table: felt under the lamp and a
/// few cards fanned out on it. Fades from one cloth to the next.
class _ClothPreview extends StatelessWidget {
  final TableCloth cloth;
  const _ClothPreview({required this.cloth});

  static final _cards = [
    for (final id in ['clubs_diff', 'spades_fix', 'diamonds_tests'])
      ?fullDeck.where((c) => c.id == id).firstOrNull,
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<_Felt>(
      tween: _FeltTween(end: _Felt.of(cloth)),
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
      builder: (context, felt, _) => Container(
        height: 150,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cs.outlineVariant),
          gradient: RadialGradient(
            center: const Alignment(0, -0.5),
            radius: 1.3,
            colors: [felt.light, felt.mid, felt.deep],
            stops: const [0, 0.5, 1],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // A small hand, fanned.
            Positioned.fill(
              left: 220,
              child: Center(
                child: SizedBox(
                  width: 240,
                  height: 120,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final (i, card) in _cards.indexed)
                        Positioned(
                          left: 20.0 + i * 66,
                          top: 14 + (i == 1 ? -6 : 0),
                          child: Transform.rotate(
                            angle: (i - 1) * 0.09,
                            child: SizedBox(
                              width: 74,
                              height: 104,
                              child: FittedBox(child: PlayingCard(card: card)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 22,
              top: 0,
              bottom: 0,
              width: 200,
              child: AnimatedSwitcher(
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, ?current],
                ),
                duration: const Duration(milliseconds: 200),
                child: Column(
                  key: ValueKey(cloth.name),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cloth.name,
                      style: AppType.serif(
                        size: 20,
                        weight: FontWeight.w600,
                        color: CardVisuals.chalk,
                      ),
                    ),
                    Text(
                      cloth.blurb,
                      style: AppType.sans(
                        size: 11.5,
                        color: CardVisuals.chalk.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Felt {
  final Color light;
  final Color mid;
  final Color deep;
  const _Felt(this.light, this.mid, this.deep);
  factory _Felt.of(TableCloth c) => _Felt(c.feltLight, c.felt, c.feltDeep);
}

class _FeltTween extends Tween<_Felt> {
  _FeltTween({super.end});

  @override
  _Felt lerp(double t) {
    final a = begin ?? end!;
    final b = end!;
    return _Felt(
      Color.lerp(a.light, b.light, t)!,
      Color.lerp(a.mid, b.mid, t)!,
      Color.lerp(a.deep, b.deep, t)!,
    );
  }
}

/// A cloth as a round swatch of felt, like the accent colours in macOS
/// settings. The chosen one wears a ring; hovering lifts it a little.
class _ClothSwatch extends StatefulWidget {
  final TableCloth cloth;
  final bool selected;
  final VoidCallback onTap;

  const _ClothSwatch({
    required this.cloth,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_ClothSwatch> createState() => _ClothSwatchState();
}

class _ClothSwatchState extends State<_ClothSwatch> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.cloth;
    final on = widget.selected;
    return Tooltip(
      message: c.name,
      waitDuration: const Duration(milliseconds: 300),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _hovered && !on ? 1.08 : 1,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 2,
                  color: on ? CardVisuals.chalk : Colors.transparent,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.3, -0.4),
                    radius: 0.95,
                    colors: [c.feltLight, c.felt, c.feltDeep],
                    stops: const [0, 0.55, 1],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A placeholder that breathes while the real rows load.
class _Pulse extends StatefulWidget {
  final Widget child;
  const _Pulse({required this.child});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(
      begin: 0.45,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
    child: widget.child,
  );
}
