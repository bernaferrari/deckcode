import 'dart:ui';
import 'package:simple_cmd/card_mode/card_visuals.dart';
import 'package:simple_cmd/theme/app_type.dart';
import 'package:flutter/material.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:simple_cmd/app/settings_provider.dart';
import 'package:codex_acp/codex_acp.dart';
import 'package:simple_cmd/settings/registry_browser.dart';
import 'package:simple_cmd/theme/agent_mark.dart';
import 'package:simple_cmd/theme/deck_icons.dart';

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
            elevation: 24,
            shadowColor: Colors.black,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: const SettingsScreen(inDialog: true),
          ),
        ),
      ),
    );
  }
}

enum _Section { agents, appearance }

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
                glyph: DeckGlyph.sparkle,
                label: 'Agents',
                selected: _section == _Section.agents,
                onTap: () => setState(() => _section = _Section.agents),
              ),
              _NavRow(
                glyph: DeckGlyph.sliders,
                label: 'Appearance',
                selected: _section == _Section.appearance,
                onTap: () => setState(() => _section = _Section.appearance),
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
                          'Switch on the ones you use. Hover one to see '
                              'the command it runs.',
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
                            _Section.appearance => [
                              _buildColorPicker(context, ref),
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
      Container(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Column(
          children: [
            for (final (i, agent) in all.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 52,
                  color: colorScheme.outlineVariant,
                ),
              _AgentRow(
                agent: agent,
                onToggle: (on) => ref
                    .read(settingsProvider.notifier)
                    .toggleAgent(agent.id, on),
                onDelete: custom.contains(agent.id)
                    ? () => ref
                          .read(settingsProvider.notifier)
                          .removeAgent(agent.id)
                    : null,
              ),
            ],
          ],
        ),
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
        return Container(
          height: 52,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainer.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(8),
          ),
        ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms);
      },
    );
  }

  void _showAddAgentDialog(BuildContext context) {
    final nameController = TextEditingController();
    final commandController = TextEditingController();
    final envController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: Theme.of(
            context,
          ).colorScheme.surface.withValues(alpha: 0.9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          title: Text(
            'Add by command',
            style: TextStyle(
              fontFamily: 'PlexSans',
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Agent Name',
                  hintText: 'e.g., My Agent',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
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
              TextField(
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
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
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
      ),
    );
  }

  Widget _buildColorPicker(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(settingsProvider).selectedColorIndex;
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Table cloth',
          style: AppType.sans(
            size: 13,
            weight: FontWeight.w600,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Sets the felt and the colour of every surface around it.',
          style: AppType.sans(size: 12, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (i, cloth) in TableCloth.all.indexed)
              _ClothSwatch(
                cloth: cloth,
                selected: i == selected,
                onTap: () =>
                    ref.read(settingsProvider.notifier).setColorIndex(i),
              ),
          ],
        ),
      ],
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

class _AgentRow extends StatelessWidget {
  final AgentConfig agent;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onDelete;

  const _AgentRow({required this.agent, required this.onToggle, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: agent.commandLine,
      waitDuration: const Duration(milliseconds: 700),
      child: InkWell(
        onTap: () => onToggle(!agent.isEnabled),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              AgentMark(id: agent.id, name: agent.name, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      agent.name,
                      style: AppType.sans(
                        size: 13.5,
                        weight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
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
              if (onDelete != null)
                _IconButton(
                  glyph: DeckGlyph.trash,
                  tooltip: 'Remove',
                  onTap: onDelete!,
                ),
              const SizedBox(width: 6),
              Transform.scale(
                scale: 0.78,
                child: Switch(
                  value: agent.isEnabled,
                  onChanged: onToggle,
                  activeThumbColor: cs.surface,
                  activeTrackColor: const Color(0xFFE2B04A),
                ),
              ),
            ],
          ),
        ),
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

/// A cloth shown as a tiny lit table with two cards on it.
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
    final cs = Theme.of(context).colorScheme;
    final c = widget.cloth;
    Widget card(double angle, double dx) => Transform.translate(
      offset: Offset(dx, 0),
      child: Transform.rotate(
        angle: angle,
        child: Container(
          width: 18,
          height: 25,
          decoration: BoxDecoration(
            color: CardVisuals.stock,
            borderRadius: BorderRadius.circular(2.5),
            boxShadow: CardVisuals.cardShadow(),
          ),
        ),
      ),
    );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 104,
              height: 68,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  width: 1.5,
                  color: widget.selected
                      ? CardVisuals.gold
                      : (_hovered ? cs.outline : Colors.transparent),
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.3),
                    radius: 1.1,
                    colors: [c.feltLight, c.felt, c.feltDeep],
                    stops: const [0, 0.55, 1],
                  ),
                ),
                child: Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [card(-0.18, -8), card(0.14, 8)],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              c.name,
              style: AppType.sans(
                size: 12,
                weight: widget.selected ? FontWeight.w600 : FontWeight.w400,
                color: widget.selected ? cs.onSurface : cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
