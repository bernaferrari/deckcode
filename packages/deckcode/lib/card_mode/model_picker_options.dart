part of 'model_picker.dart';

/// Agents with no models to pick: just the agents, as a list of rows. The
/// one in play wears a check; while it starts, or if it fails, its row says
/// so in place of its subtitle.
class _AgentList extends StatelessWidget {
  final List<PickerAgent> agents;
  final String selectedId;
  final PickerLink link;
  final String? error;
  final VoidCallback? onRetry;
  final ValueChanged<String> onSelect;

  const _AgentList({
    required this.agents,
    required this.selectedId,
    required this.link,
    required this.onSelect,
    this.error,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: _PanelState._panelHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in agents)
                _AgentRow(
                  agent: a,
                  selected: a.id == selectedId,
                  link: a.id == selectedId ? link : PickerLink.none,
                  error: error,
                  onRetry: onRetry,
                  onTap: () => onSelect(a.id),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgentRow extends StatefulWidget {
  final PickerAgent agent;
  final bool selected;
  final PickerLink link;
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback onTap;

  const _AgentRow({
    required this.agent,
    required this.selected,
    required this.link,
    required this.onTap,
    this.error,
    this.onRetry,
  });

  @override
  State<_AgentRow> createState() => _AgentRowState();
}

class _AgentRowState extends State<_AgentRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.agent;
    final muted = AppType.sans(size: 12, color: CardVisuals.inkMutedOnStock);
    final String? line = switch (widget.link) {
      PickerLink.connecting => 'Connecting…',
      PickerLink.failed => widget.error ?? 'Did not start',
      _ => a.subtitle,
    };
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DeckButton(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: widget.selected || _hovered
                ? CardVisuals.inkBlack.withValues(
                    alpha: widget.selected ? 0.06 : 0.04,
                  )
                : Colors.transparent,
            borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
          ),
          child: Row(
            children: [
              AgentMark(id: a.id, name: a.name, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      a.name,
                      style: AppType.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: CardVisuals.inkBlack,
                      ),
                    ),
                    if (line != null && line.isNotEmpty)
                      Text(
                        line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: widget.link == PickerLink.failed
                            ? muted.copyWith(color: CardVisuals.inkRed)
                            : muted,
                      ),
                  ],
                ),
              ),
              if (widget.link == PickerLink.connecting)
                const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: CardVisuals.inkMutedOnStock,
                  ),
                )
              else if (widget.link == PickerLink.failed &&
                  widget.onRetry != null)
                TextButton(
                  onPressed: widget.onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: CardVisuals.inkBlack,
                    visualDensity: VisualDensity.compact,
                    textStyle: AppType.sans(size: 12, weight: FontWeight.w600),
                  ),
                  child: const Text('Try again'),
                )
              else if (widget.selected)
                const DeckIcon(
                  DeckGlyph.check,
                  size: 16,
                  color: CardVisuals.inkBlack,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The agents, as their marks down the left edge. The selected one wears a
/// red ink tab.
class _Rail extends StatelessWidget {
  final List<PickerAgent> agents;
  final String selectedId;
  final ValueChanged<String> onSelect;

  const _Rail({
    required this.agents,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      color: CardVisuals.inkBlack.withValues(alpha: 0.03),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SingleChildScrollView(
        child: Column(
          children: [
            for (final a in agents)
              _RailItem(
                agent: a,
                selected: a.id == selectedId,
                onTap: () => onSelect(a.id),
              ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatefulWidget {
  final PickerAgent agent;
  final bool selected;
  final VoidCallback onTap;

  const _RailItem({
    required this.agent,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.agent;
    return Tooltip(
      message: a.subtitle == null || a.subtitle!.isEmpty
          ? a.name
          : '${a.name}\n${a.subtitle}',
      preferBelow: false,
      waitDuration: const Duration(milliseconds: 350),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: DeckButton(
          onTap: widget.onTap,
          child: SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: widget.selected
                        ? CardVisuals.inkBlack.withValues(alpha: 0.08)
                        : _hovered
                        ? CardVisuals.inkBlack.withValues(alpha: 0.05)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 120),
                    opacity: 1,
                    child: AgentMark(id: a.id, name: a.name, size: 22),
                  ),
                ),
                Positioned(
                  left: 0,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    width: 3,
                    height: widget.selected ? 22 : 0,
                    decoration: BoxDecoration(
                      color: CardVisuals.inkRed,
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(2),
                      ),
                    ),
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

class _ModelRow extends StatelessWidget {
  final AcpConfigValue value;
  final bool checked;
  final bool highlighted;
  final String? shortcut;
  final VoidCallback onHover;
  final VoidCallback onTap;

  const _ModelRow({
    required this.value,
    required this.checked,
    required this.highlighted,
    required this.shortcut,
    required this.onHover,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final description = value.description;
    final row = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(),
      child: DeckButton(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          margin: const EdgeInsets.symmetric(vertical: 1),
          padding: const EdgeInsets.only(left: 10, right: 6),
          decoration: BoxDecoration(
            color: highlighted
                ? CardVisuals.inkBlack.withValues(alpha: 0.075)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              // Name and check share what is left; the shortcut always
              // ends on the same right edge.
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        value.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.sans(
                          size: 13,
                          weight: checked ? FontWeight.w600 : FontWeight.w400,
                          color: CardVisuals.inkBlack,
                        ),
                      ),
                    ),
                    if (checked) ...[
                      const SizedBox(width: 6),
                      const DeckIcon(
                        DeckGlyph.check,
                        size: 12,
                        weight: 2.2,
                        color: CardVisuals.inkRed,
                      ),
                    ],
                  ],
                ),
              ),
              if (value.group case final g?)
                Padding(
                  padding: const EdgeInsets.only(left: 8, right: 8),
                  child: Text(
                    g,
                    style: AppType.sans(
                      size: 11,
                      color: CardVisuals.inkMutedOnStock,
                    ),
                  ),
                ),
              if (shortcut case final s?) _Shortcut(s, strong: highlighted),
            ],
          ),
        ),
      ),
    );
    if (description == null || description.isEmpty) return row;
    return Tooltip(
      message: description,
      waitDuration: const Duration(milliseconds: 700),
      preferBelow: false,
      child: row,
    );
  }
}

/// A quiet "⌘1" tag: one small rounded label, not a row of keycaps.
class _Shortcut extends StatelessWidget {
  final String keys;
  final bool strong;
  const _Shortcut(this.keys, {required this.strong});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      width: 30,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CardVisuals.inkBlack.withValues(alpha: strong ? 0.08 : 0.045),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        keys,
        style: AppType.sans(
          size: 11,
          weight: FontWeight.w500,
          color: CardVisuals.inkMutedOnStock.withValues(
            alpha: strong ? 1 : 0.75,
          ),
        ).copyWith(height: 1),
      ),
    );
  }
}

/// Stands in for the model list when there is none to show.
class _EmptyModels extends StatelessWidget {
  final PickerAgent agent;
  final PickerLink link;
  final String? error;
  final VoidCallback? onRetry;

  const _EmptyModels({
    required this.agent,
    required this.link,
    this.error,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final muted = AppType.sans(size: 12.5, color: CardVisuals.inkMutedOnStock);
    final Widget body = switch (link) {
      PickerLink.connecting => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(
              strokeWidth: 1.8,
              color: CardVisuals.inkMutedOnStock,
            ),
          ),
          const SizedBox(height: 12),
          Text('Connecting to ${agent.name}…', style: muted),
          const SizedBox(height: 2),
          Text(
            'Its models show up here once it is ready.',
            style: muted.copyWith(fontSize: 11.5),
          ),
        ],
      ),
      PickerLink.failed => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${agent.name} did not start',
            style: muted.copyWith(color: CardVisuals.inkRed),
          ),
          if (error case final e?) ...[
            const SizedBox(height: 4),
            Text(
              e,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: muted.copyWith(fontSize: 11.5),
            ),
          ],
          if (onRetry case final retry?) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: retry,
              style: TextButton.styleFrom(
                foregroundColor: CardVisuals.inkBlack,
                textStyle: AppType.sans(size: 12.5, weight: FontWeight.w600),
              ),
              child: const Text('Try again'),
            ),
          ],
        ],
      ),
      PickerLink.none => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AgentMark(id: agent.id, name: agent.name, size: 28),
          const SizedBox(height: 12),
          Text(agent.name, style: muted.copyWith(color: CardVisuals.inkBlack)),
          if (agent.subtitle case final s?) ...[
            const SizedBox(height: 2),
            Text(s, textAlign: TextAlign.center, style: muted),
          ],
        ],
      ),
      PickerLink.ready => Text(
        '${agent.name} has no models to choose from.',
        textAlign: TextAlign.center,
        style: muted,
      ),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: body,
      ),
    );
  }
}

/// How hard the model thinks, and any other settings the agent offers.
class _Side extends StatelessWidget {
  final AcpConfigOption? model;
  final AcpConfigOption? effort;
  final List<AcpConfigOption> others;
  final void Function(String optionId, String value) onSetOption;

  const _Side({
    required this.model,
    required this.effort,
    required this.others,
    required this.onSetOption,
  });

  /// Two or three short choices read better as a switch than as a list.
  static bool _compact(AcpConfigOption o) =>
      o.values.length <= 3 && o.values.every((v) => v.name.length <= 7);

  @override
  Widget build(BuildContext context) {
    final sections = [?effort, ...others];
    final label = AppType.sans(
      size: 11.5,
      weight: FontWeight.w600,
      color: CardVisuals.inkMutedOnStock,
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        for (final (i, option) in sections.indexed) ...[
          if (i > 0)
            const Divider(
              height: 17,
              thickness: 1,
              indent: 14,
              endIndent: 14,
              color: CardVisuals.stockEdge,
            ),
          // Every switch reads the same way: its name on one line, never
          // cut, and the choices under it on the right, where the
          // reasoning checkmarks sit.
          if (option != effort && _compact(option))
            Padding(
              padding: EdgeInsets.fromLTRB(14, i == 0 ? 12 : 2, 14, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(option.name, style: label),
                  const SizedBox(height: 6),
                  _Segmented(
                    option: option,
                    onSelect: (v) {
                      HapticFeedback.selectionClick();
                      if (v != option.currentValue) {
                        onSetOption(option.id, v);
                      }
                    },
                  ),
                ],
              ),
            )
          else ...[
            Padding(
              padding: EdgeInsets.fromLTRB(14, i == 0 ? 13 : 4, 14, 6),
              child: Row(
                children: [
                  Text(
                    option == effort ? 'Reasoning' : option.name,
                    style: label,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      option == effort ? (model?.current?.name ?? '') : '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: AppType.sans(
                        size: 11,
                        color: CardVisuals.inkMutedOnStock.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final v in option.values)
              _SideRow(
                value: v,
                checked: v.value == option.currentValue,
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (v.value != option.currentValue) {
                    onSetOption(option.id, v.value);
                  }
                },
              ),
          ],
        ],
      ],
    );
  }
}

/// A small switch for an option with a couple of short choices.
class _Segmented extends StatelessWidget {
  final AcpConfigOption option;
  final ValueChanged<String> onSelect;
  const _Segmented({required this.option, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: CardVisuals.inkBlack.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        children: [
          for (final v in option.values)
            _SegmentButton(
              value: v,
              selected: v.value == option.currentValue,
              onTap: () => onSelect(v.value),
            ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final AcpConfigValue value;
  final bool selected;
  final VoidCallback onTap;
  const _SegmentButton({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Segments share the width equally, so the switch spans the column.
    final button = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: DeckButton(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            value.name,
            style: AppType.sans(
              size: 12,
              weight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected
                  ? CardVisuals.inkBlack
                  : CardVisuals.inkMutedOnStock,
            ),
          ),
        ),
      ),
    );
    final d = value.description;
    if (d == null || d.isEmpty) return Expanded(child: button);
    return Expanded(
      child: Tooltip(
        message: d,
        waitDuration: const Duration(milliseconds: 700),
        child: button,
      ),
    );
  }
}

class _SideRow extends StatefulWidget {
  final AcpConfigValue value;
  final bool checked;
  final VoidCallback onTap;

  const _SideRow({
    required this.value,
    required this.checked,
    required this.onTap,
  });

  @override
  State<_SideRow> createState() => _SideRowState();
}

class _SideRowState extends State<_SideRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final description = widget.value.description;
    final row = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DeckButton(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          height: 30,
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _hovered
                ? CardVisuals.inkBlack.withValues(alpha: 0.075)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.value.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.sans(
                    size: 13,
                    weight: widget.checked ? FontWeight.w600 : FontWeight.w400,
                    color: CardVisuals.inkBlack,
                  ),
                ),
              ),
              if (widget.checked)
                const DeckIcon(
                  DeckGlyph.check,
                  size: 13,
                  weight: 2.2,
                  color: CardVisuals.inkRed,
                ),
            ],
          ),
        ),
      ),
    );
    if (description == null || description.isEmpty) return row;
    return Tooltip(
      message: description,
      waitDuration: const Duration(milliseconds: 700),
      preferBelow: false,
      child: row,
    );
  }
}
