part of 'card_mode_screen.dart';

/// A menu row printed on card stock: a title, an optional line under it,
/// and a check when it is the current choice.
PopupMenuItem<T> _paperItem<T>({
  required T value,
  required String title,
  String? subtitle,
  bool checked = false,
  Widget? leading,
}) {
  return PopupMenuItem<T>(
    value: value,
    padding: EdgeInsets.zero,
    height: 0,
    child: _PaperMenuRow(
      title: title,
      subtitle: subtitle,
      checked: checked,
      leading: leading,
    ),
  );
}

class _PaperMenuRow extends StatefulWidget {
  final String title;
  final String? subtitle;
  final bool checked;
  final Widget? leading;

  const _PaperMenuRow({
    required this.title,
    required this.subtitle,
    required this.checked,
    this.leading,
  });

  @override
  State<_PaperMenuRow> createState() => _PaperMenuRowState();
}

class _PaperMenuRowState extends State<_PaperMenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final subtitle = widget.subtitle;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        padding: const EdgeInsets.fromLTRB(11, 7, 10, 7),
        decoration: BoxDecoration(
          color: _hovered
              ? CardVisuals.inkBlack.withValues(alpha: 0.085)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            if (widget.leading case final leading?) ...[
              leading,
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    style: AppType.sans(
                      size: 13,
                      weight: FontWeight.w500,
                      color: CardVisuals.inkBlack,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.sans(
                        size: 11.5,
                        color: CardVisuals.inkMutedOnStock,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 14,
              child: widget.checked
                  ? const DeckIcon(
                      DeckGlyph.check,
                      size: 15,
                      weight: 2.2,
                      color: CardVisuals.inkRed,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// The project in the top bar's breadcrumb. Clicking it starts a new
/// session there; nothing is kept until something is sent in it.
class _ProjectCrumb extends StatefulWidget {
  final Project project;
  final VoidCallback onTap;
  const _ProjectCrumb({required this.project, required this.onTap});

  @override
  State<_ProjectCrumb> createState() => _ProjectCrumbState();
}

class _ProjectCrumbState extends State<_ProjectCrumb> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = _hovered ? CardVisuals.chalk : CardVisuals.chalkMuted;
    return Tooltip(
      message: 'New session in ${widget.project.name}',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: _hovered
                  ? CardVisuals.chalk.withValues(alpha: 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProjectIcon(project: widget.project, size: 16),
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    widget.project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.sans(
                      size: 14,
                      weight: FontWeight.w500,
                      color: color,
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

/// A text label that opens a cream paper menu. [onPaper] inks the label for
/// sitting on card stock instead of the felt.
class _PaperMenu<T> extends StatefulWidget {
  final String label;
  final String tooltip;
  final List<PopupMenuEntry<T>> items;
  final ValueChanged<T> onSelected;
  final bool onPaper;
  final DeckGlyph? icon;

  /// Drawn before the label in place of [icon], e.g. an agent's mark.
  final Widget? leading;

  const _PaperMenu({
    super.key,
    required this.label,
    required this.tooltip,
    required this.items,
    required this.onSelected,
    this.onPaper = false,
    this.icon,
    this.leading,
  });

  @override
  State<_PaperMenu<T>> createState() => _PaperMenuState<T>();
}

class _PaperMenuState<T> extends State<_PaperMenu<T>> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.onPaper
        ? (_hovered ? CardVisuals.inkBlack : CardVisuals.inkMutedOnStock)
        : (_hovered ? CardVisuals.chalk : CardVisuals.chalkMuted);
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        hoverColor: Colors.transparent,
        highlightColor: CardVisuals.inkBlack.withValues(alpha: 0.05),
        splashFactory: NoSplash.splashFactory,
        dividerTheme: DividerThemeData(
          color: CardVisuals.stockEdge,
          thickness: 1,
          space: 9,
        ),
      ),
      child: _buildMenu(color),
    );
  }

  Widget _buildMenu(Color color) {
    return PopupMenuButton<T>(
      tooltip: widget.tooltip,
      color: CardVisuals.stock,
      elevation: 8,
      offset: Offset(0, widget.onPaper ? -8 : 30),
      position: widget.onPaper
          ? PopupMenuPosition.over
          : PopupMenuPosition.under,
      menuPadding: const EdgeInsets.symmetric(vertical: 5),
      popUpAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 160),
        reverseDuration: Duration(milliseconds: 90),
      ),
      constraints: const BoxConstraints(minWidth: 260, maxWidth: 340),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
      ),
      onSelected: widget.onSelected,
      itemBuilder: (_) => widget.items,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: widget.onPaper
              ? const EdgeInsets.fromLTRB(7, 4, 4, 4)
              : const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: widget.onPaper && _hovered
                ? CardVisuals.inkBlack.withValues(alpha: 0.06)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.leading case final leading?) ...[
                leading,
                const SizedBox(width: 7),
              ] else if (widget.icon case final icon?) ...[
                DeckIcon(icon, size: 13, color: color),
                const SizedBox(width: 5),
              ],
              Text(
                widget.label,
                style: AppType.sans(
                  size: widget.onPaper ? 12 : 13,
                  weight: widget.onPaper ? FontWeight.w500 : FontWeight.w400,
                  color: color,
                ),
              ),
              const SizedBox(width: 2),
              DeckIcon(DeckGlyph.chevronDown, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIcon extends StatefulWidget {
  final DeckGlyph icon;
  final bool active;
  final VoidCallback onTap;
  const _HeaderIcon({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  State<_HeaderIcon> createState() => _HeaderIconState();
}

class _HeaderIconState extends State<_HeaderIcon> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final lit = widget.active || _hovered;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DeckButton(
        label: widget.icon == DeckGlyph.cards
            ? 'My collection'
            : widget.active
            ? 'Close terminal'
            : 'Open terminal',
        selected: widget.active,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: CardVisuals.chalk.withValues(alpha: _hovered ? 0.07 : 0),
            borderRadius: BorderRadius.circular(8),
          ),
          // On, the icon fills in, as macOS toolbar toggles do.
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.active ? 1 : 0),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            builder: (context, fill, _) => DeckIcon(
              widget.icon,
              size: 18,
              fill: fill,
              color: lit ? CardVisuals.chalk : CardVisuals.chalkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
