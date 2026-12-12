import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/theme/deck_icons.dart';

import 'card_visuals.dart';
import 'repo_radar.dart';

const _added = Color(0xFF7FC48A);
const _removed = Color(0xFFE8857D);

/// The repository in one line: name, branch, and the size of the change.
/// Opens a panel with the changes and the branches to switch to.
class RepoChip extends StatefulWidget {
  final RepoSnapshot repo;
  final bool simulated;
  final Future<List<String>> Function() loadBranches;

  /// Returns why the switch failed, or null when it worked.
  final Future<String?> Function(String branch) onSwitch;

  /// Actions on the change: ask the agent to commit or review it, or show
  /// git's own view in the terminal.
  final VoidCallback? onCommit;
  final VoidCallback? onReview;
  final VoidCallback? onShowStatus;

  const RepoChip({
    super.key,
    required this.repo,
    this.simulated = false,
    required this.loadBranches,
    required this.onSwitch,
    this.onCommit,
    this.onReview,
    this.onShowStatus,
  });

  @override
  State<RepoChip> createState() => _RepoChipState();
}

class _RepoChipState extends State<RepoChip> {
  final _controller = MenuController();
  bool _hovered = false;
  List<String>? _branches;
  String? _switching;
  String? _error;

  Future<void> _open() async {
    setState(() {
      _error = null;
      _branches = null;
    });
    _controller.open();
    final branches = await widget.loadBranches();
    if (mounted) setState(() => _branches = branches);
  }

  Future<void> _switch(String branch) async {
    setState(() {
      _switching = branch;
      _error = null;
    });
    final error = await widget.onSwitch(branch);
    if (!mounted) return;
    setState(() {
      _switching = null;
      _error = error;
    });
    if (error == null) _controller.close();
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    return MenuAnchor(
      controller: _controller,
      alignmentOffset: const Offset(-200, 10),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(CardVisuals.panel),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(8),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: 0.6),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
            side: BorderSide(color: CardVisuals.panelEdge),
          ),
        ),
      ),
      menuChildren: [_panel(repo)],
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: () => _controller.isOpen ? _controller.close() : _open(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: CardVisuals.chalk.withValues(alpha: _hovered ? 0.08 : 0),
              borderRadius: BorderRadius.circular(8),
            ),
            child: _Summary(repo: repo, maxNameWidth: 160, compact: true),
          ),
        ),
      ),
    );
  }

  Widget _panel(RepoSnapshot repo) {
    final branches = _branches;
    return SizedBox(
      width: 360,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Heading('Changes'),
            const SizedBox(height: 10),
            _Summary(repo: repo, maxNameWidth: 190, expand: true),
            if (repo.hasChanges) ...[
              const SizedBox(height: 10),
              for (final f in repo.changedFiles.take(6)) _FileRow(path: f),
              if (repo.changedFileCount > 6)
                Padding(
                  padding: const EdgeInsets.only(left: 23, top: 2),
                  child: Text(
                    '${repo.changedFileCount - 6} more',
                    style: AppType.sans(
                      size: 12,
                      color: CardVisuals.chalkFaint,
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 23),
                child: Text(
                  _changeLine(repo),
                  style: AppType.sans(size: 12, color: CardVisuals.chalkFaint),
                ),
              ),
            ] else ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 23),
                child: Text(
                  'Nothing changed since the last commit',
                  style: AppType.sans(size: 12, color: CardVisuals.chalkFaint),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 0,
              runSpacing: 6,
              children: [
                if (repo.hasChanges && widget.onCommit != null) ...[
                  _Action(
                    glyph: DeckGlyph.check,
                    label: 'Commit',
                    primary: true,
                    onTap: () {
                      _controller.close();
                      widget.onCommit!();
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                if (repo.hasChanges && widget.onReview != null) ...[
                  _Action(
                    glyph: DeckGlyph.search,
                    label: 'Review',
                    onTap: () {
                      _controller.close();
                      widget.onReview!();
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                if (widget.onShowStatus != null)
                  _Action(
                    glyph: DeckGlyph.terminal,
                    label: 'Terminal',
                    onTap: () {
                      _controller.close();
                      widget.onShowStatus!();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(
              height: 1,
              color: CardVisuals.chalk.withValues(alpha: 0.08),
            ),
            const SizedBox(height: 14),
            _Heading(
              widget.simulated ? 'Branches · read-only in Demo' : 'Branches',
            ),
            const SizedBox(height: 6),
            if (branches == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: CardVisuals.chalkMuted,
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                // Not a ListView: the menu measures its content's intrinsic
                // width, which a lazy list can't give, and the panel failed
                // to lay out and vanished as it opened.
                child: SingleChildScrollView(
                  primary: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final b in branches)
                        _BranchRow(
                          name: b,
                          current: b == repo.branch,
                          busy: _switching == b,
                          onTap:
                              widget.simulated ||
                                  b == repo.branch ||
                                  _switching != null
                              ? null
                              : () => _switch(b),
                        ),
                    ],
                  ),
                ),
              ),
            if (_error case final error?) ...[
              const SizedBox(height: 8),
              Text(
                error,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppType.sans(size: 11.5, color: _removed, height: 1.35),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _changeLine(RepoSnapshot repo) {
    final parts = [
      repo.changedFileCount == 1
          ? '1 file changed'
          : '${repo.changedFileCount} files changed',
      if (repo.stagedFileCount > 0) '${repo.stagedFileCount} staged',
      if (repo.untrackedCount > 0) '${repo.untrackedCount} new',
      if (repo.ahead case final a? when a > 0)
        a == 1 ? '1 commit to push' : '$a commits to push',
    ];
    return parts.join(' · ');
  }
}

class _Summary extends StatelessWidget {
  final RepoSnapshot repo;
  final double maxNameWidth;
  final bool expand;

  /// In the header: the branch only (the sidebar names the project), and
  /// the counts shortened.
  final bool compact;

  const _Summary({
    required this.repo,
    required this.maxNameWidth,
    this.expand = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final branch = repo.branch ?? 'detached';
    final label = compact ? branch : [?repo.name, branch].join(' · ');
    final count = compact ? RepoSnapshot.shortCount : (int n) => '$n';
    return Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        DeckIcon(DeckGlyph.branch, size: 15, color: CardVisuals.chalkMuted),
        const SizedBox(width: 8),
        Flexible(
          fit: expand ? FlexFit.tight : FlexFit.loose,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxNameWidth),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.sans(
                size: 12.5,
                weight: compact ? FontWeight.w500 : FontWeight.w400,
                color: CardVisuals.chalk,
              ),
            ),
          ),
        ),
        if (repo.hasChanges || !compact) ...[
          const SizedBox(width: 10),
          Text(
            '+${count(repo.insertions)}',
            style: AppType.mono(size: 11.5, color: _added),
          ),
          const SizedBox(width: 5),
          Text(
            '−${count(repo.deletions)}',
            style: AppType.mono(size: 11.5, color: _removed),
          ),
        ],
      ],
    );
  }
}

/// One changed file: its name, and the folder it sits in, faint.
class _FileRow extends StatelessWidget {
  final String path;
  const _FileRow({required this.path});

  @override
  Widget build(BuildContext context) {
    final clean = path.trim();
    final slash = clean.lastIndexOf('/');
    final name = slash == -1 ? clean : clean.substring(slash + 1);
    final dir = slash == -1 ? '' : clean.substring(0, slash);
    return Padding(
      padding: const EdgeInsets.only(left: 23, bottom: 3),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: name,
              style: AppType.mono(size: 11.5, color: CardVisuals.chalkMuted),
            ),
            if (dir.isNotEmpty)
              TextSpan(
                text: '  $dir',
                style: AppType.mono(size: 11, color: CardVisuals.chalkFaint),
              ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppType.sans(size: 12, color: CardVisuals.chalkFaint));
}

class _BranchRow extends StatefulWidget {
  final String name;
  final bool current;
  final bool busy;
  final VoidCallback? onTap;

  const _BranchRow({
    required this.name,
    required this.current,
    required this.busy,
    required this.onTap,
  });

  @override
  State<_BranchRow> createState() => _BranchRowState();
}

class _BranchRowState extends State<_BranchRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final live = widget.onTap != null;
    return MouseRegion(
      cursor: live ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: CardVisuals.chalk.withValues(
              alpha: _hovered && live ? 0.07 : 0,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.mono(
                    size: 12,
                    color: widget.current
                        ? CardVisuals.chalk
                        : CardVisuals.chalkMuted,
                  ),
                ),
              ),
              if (widget.busy)
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: CardVisuals.chalkMuted,
                  ),
                )
              else if (widget.current)
                const DeckIcon(
                  DeckGlyph.check,
                  size: 14,
                  weight: 2,
                  color: _added,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small button in the changes card. The primary one is the gold
/// call to action; the rest are quiet.
class _Action extends StatefulWidget {
  final DeckGlyph glyph;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  const _Action({
    required this.glyph,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  @override
  State<_Action> createState() => _ActionState();
}

class _ActionState extends State<_Action> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final primary = widget.primary;
    final fg = primary ? CardVisuals.inkBlack : CardVisuals.chalk;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: primary
                ? Color.lerp(
                    CardVisuals.gold,
                    Colors.white,
                    _hovered ? 0.12 : 0,
                  )
                : CardVisuals.chalk.withValues(alpha: _hovered ? 0.12 : 0.06),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DeckIcon(widget.glyph, size: 14, weight: 2, color: fg),
              const SizedBox(width: 6),
              Text(
                widget.label,
                style: AppType.sans(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
