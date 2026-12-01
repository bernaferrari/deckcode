import 'dart:math' as math;
import 'package:deckcode/theme/deck_icons.dart';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/app/settings_provider.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/card_mode_provider.dart';
import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:deckcode/projects/projects_provider.dart';
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:deckcode/terminal/widgets/smart_command_input.dart';
import 'package:deckcode/theme/app_type.dart';

String greetingFor(DateTime now) => switch (now.hour) {
  < 5 => 'Burning the midnight oil',
  < 12 => 'Good morning',
  < 18 => 'Good afternoon',
  _ => 'Good evening',
};

/// Shown when the session has no messages yet.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _controller = CommandTextEditingController();
  final _focusNode = FocusNode();
  String? _selectedAgent;

  static const _starters = [
    (CardSuit.clubs, 'Explain this code'),
    (CardSuit.spades, 'Fix this bug'),
    (CardSuit.diamonds, 'Write tests for'),
    (CardSuit.spades, 'Refactor this'),
    (CardSuit.diamonds, '/review changes'),
  ];

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _selectedAgent == null) return;

    final settings = ref.read(settingsProvider);
    final agent = settings.agents.firstWhere(
      (a) => a.name == _selectedAgent,
      orElse: () => settings.agents.first,
    );

    final activeSessionId = ref.read(terminalProvider).activeSessionId;
    await ref
        .read(terminalProvider.notifier)
        .connectAgent(agent, sessionId: activeSessionId);

    await ref.read(terminalProvider.notifier).submitCommand(trimmed);
    _controller.clear();
  }

  void _insertStarter(String text) {
    _controller.text = '$text ';
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    _focusNode.requestFocus();
  }

  Future<void> _moveTo(String? path) async {
    path ??= await getDirectoryPath(confirmButtonText: 'Open');
    if (path == null) return;
    ref.read(projectsProvider.notifier).add(path);
    final id = ref.read(terminalProvider).activeSessionId;
    await ref.read(terminalProvider.notifier).setWorkingDirectory(id, path);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabledAgents = ref.watch(settingsProvider).enabledAgents;
    final projectPath =
        ref.watch(
          terminalProvider.select(
            (s) => s.sessions
                .firstWhere((x) => x.id == s.activeSessionId)
                .workingDirectory,
          ),
        ) ??
        defaultProjectPath();
    final project = Project(projectPath);
    final branch = ref.watch(projectBranchProvider(projectPath)).value;

    if (_selectedAgent == null && enabledAgents.isNotEmpty) {
      _selectedAgent = enabledAgents.first.name;
    }

    final muted = colorScheme.onSurfaceVariant;

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${greetingFor(DateTime.now())}.',
                  style: AppType.serif(
                    size: 32,
                    weight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'What are we building in ',
                      style: AppType.sans(size: 14.5, color: muted),
                    ),
                    _ProjectPicker(project: project, onSelected: _moveTo),
                    if (branch != null)
                      Text(
                        '  on $branch',
                        style: AppType.mono(
                          size: 12.5,
                          color: muted.withValues(alpha: 0.7),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 30),
                if (enabledAgents.isNotEmpty) ...[
                  Wrap(
                    spacing: 4,
                    runSpacing: 6,
                    children: [
                      for (final agent in enabledAgents)
                        _AgentTab(
                          label: agent.name,
                          selected: agent.name == _selectedAgent,
                          onTap: () =>
                              setState(() => _selectedAgent = agent.name),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                SmartCommandInput(
                  isHero: true,
                  controller: _controller,
                  focusNode: _focusNode,
                  hintText:
                      'Ask ${_selectedAgent ?? 'the agent'}. @ attaches files, / runs commands',
                  onSubmitted: _submit,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (suit, text) in _starters)
                      _StarterChip(
                        suit: suit,
                        label: text,
                        onTap: () => _insertStarter(text),
                      ),
                  ],
                ),
                const SizedBox(height: 44),
                _CardTableTile(
                  onTap: () => ref.read(cardModeProvider.notifier).enable(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectPicker extends StatefulWidget {
  final Project project;
  final ValueChanged<String?> onSelected;

  const _ProjectPicker({required this.project, required this.onSelected});

  @override
  State<_ProjectPicker> createState() => _ProjectPickerState();
}

class _ProjectPickerState extends State<_ProjectPicker> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Consumer(
      builder: (context, ref, _) {
        final projects = ref.watch(projectsProvider);
        return PopupMenuButton<String>(
          tooltip: widget.project.shortPath,
          offset: const Offset(0, 28),
          color: colorScheme.surfaceContainerHigh,
          menuPadding: const EdgeInsets.symmetric(vertical: 4),
          constraints: const BoxConstraints(minWidth: 240, maxWidth: 360),
          onSelected: (v) => widget.onSelected(v.isEmpty ? null : v),
          itemBuilder: (_) => [
            for (final p in projects.where((p) => p != widget.project))
              PopupMenuItem(
                value: p.path,
                height: 40,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      p.name,
                      style: AppType.sans(
                        size: 13,
                        weight: FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      p.shortPath,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.mono(
                        size: 10.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            if (projects.any((p) => p != widget.project))
              const PopupMenuDivider(height: 9),
            PopupMenuItem(
              value: '',
              height: 34,
              child: Text(
                'Open another folder…',
                style: AppType.sans(size: 13, color: colorScheme.onSurface),
              ),
            ),
          ],
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 110),
              padding: const EdgeInsets.fromLTRB(7, 2, 4, 2),
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(
                  alpha: _hovered ? 0.1 : 0.05,
                ),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.project.name,
                    style: AppType.sans(
                      size: 14.5,
                      weight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  DeckIcon(
                    DeckGlyph.chevronDown,
                    size: 17,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AgentTab extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AgentTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_AgentTab> createState() => _AgentTabState();
}

class _AgentTabState extends State<_AgentTab> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selected = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: selected
                ? colorScheme.onSurface.withValues(alpha: 0.1)
                : _hovered
                ? colorScheme.onSurface.withValues(alpha: 0.05)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            widget.label,
            style: AppType.sans(
              size: 13,
              weight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected || _hovered
                  ? colorScheme.onSurface
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _StarterChip extends StatefulWidget {
  final CardSuit suit;
  final String label;
  final VoidCallback onTap;

  const _StarterChip({
    required this.suit,
    required this.label,
    required this.onTap,
  });

  @override
  State<_StarterChip> createState() => _StarterChipState();
}

class _StarterChipState extends State<_StarterChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final red =
        widget.suit == CardSuit.hearts || widget.suit == CardSuit.diamonds;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.fromLTRB(9, 6, 11, 6),
          decoration: BoxDecoration(
            color: _hovered
                ? colorScheme.onSurface.withValues(alpha: 0.06)
                : Colors.transparent,
            border: Border.all(
              color: _hovered
                  ? colorScheme.outline
                  : colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SuitPip(
                suit: widget.suit,
                size: 9,
                color: red
                    ? const Color(0xFFE8857D)
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 7),
              Text(
                widget.label,
                style: AppType.sans(
                  size: 12.5,
                  color: _hovered
                      ? colorScheme.onSurface
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A felt tile with three cards that fan out on hover.
class _CardTableTile extends StatefulWidget {
  final VoidCallback onTap;
  const _CardTableTile({required this.onTap});

  @override
  State<_CardTableTile> createState() => _CardTableTileState();
}

class _CardTableTileState extends State<_CardTableTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.7, -0.4),
              radius: 1.6,
              colors: [
                _hovered ? CardVisuals.feltLight : CardVisuals.felt,
                CardVisuals.feltDeep,
              ],
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: CardVisuals.rule),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 84,
                height: 56,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final (i, suit) in const [
                      CardSuit.clubs,
                      CardSuit.diamonds,
                      CardSuit.spades,
                    ].indexed)
                      _MiniCard(suit: suit, index: i, fanned: _hovered),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Play a hand instead',
                      style: AppType.serif(
                        size: 16,
                        weight: FontWeight.w500,
                        color: CardVisuals.chalk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Compose prompts as cards, with house rules that apply to every prompt.',
                      style: AppType.sans(
                        size: 12.5,
                        color: CardVisuals.chalkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSlide(
                offset: Offset(_hovered ? 0.15 : 0, 0),
                duration: const Duration(milliseconds: 160),
                child: DeckIcon(
                  DeckGlyph.arrowRight,
                  size: 16,
                  color: CardVisuals.chalkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  final CardSuit suit;
  final int index;
  final bool fanned;

  const _MiniCard({
    required this.suit,
    required this.index,
    required this.fanned,
  });

  @override
  Widget build(BuildContext context) {
    final spread = fanned ? 1.0 : 0.55;
    final angle = (index - 1) * 0.16 * spread;
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      left: 18 + (index - 1) * 17 * spread,
      top: fanned && index == 1 ? 0 : 4,
      child: AnimatedRotation(
        turns: angle / (2 * math.pi),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        child: Container(
          width: 36,
          height: 50,
          decoration: BoxDecoration(
            color: CardVisuals.stock,
            borderRadius: BorderRadius.circular(4),
            boxShadow: CardVisuals.cardShadow(lift: fanned ? 0.4 : 0),
          ),
          alignment: Alignment.center,
          child: SuitPip(suit: suit, size: 14, color: CardVisuals.ink(suit)),
        ),
      ),
    );
  }
}
