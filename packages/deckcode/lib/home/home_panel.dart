import 'package:deckcode/theme/deck_button.dart';
import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/app/keyboard_shortcuts_dialog.dart';
import 'package:deckcode/app/layout_provider.dart';
import 'package:deckcode/history/history_screen.dart';
import 'package:deckcode/usage/usage_screen.dart';
import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:deckcode/profiles/profile_provider.dart';
import 'package:deckcode/projects/projects_provider.dart';
import 'package:deckcode/terminal/models/session.dart';
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:deckcode/app/window_drag_area.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/settings/settings_screen.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:deckcode/home/project_icon.dart';

/// Picks a folder and opens a fresh session in it.
Future<void> addProjectAndStart(WidgetRef ref) async {
  final context = ref.context;
  final path = await getDirectoryPath(confirmButtonText: 'Open');
  if (path == null || !context.mounted) return;
  ref.read(projectsProvider.notifier).add(path);
  await ref
      .read(terminalProvider.notifier)
      .createSession('New session', workingDirectory: path);
}

/// Projects with their sessions, most recently used first.
List<(Project, List<Session>)> groupSessionsByProject(
  List<Session> sessions,
  List<Project> projects,
) {
  final groups = <Project, List<Session>>{
    for (final p in projects) p: <Session>[],
  };
  final fallback = defaultProjectPath();
  for (final s in sessions) {
    groups
        .putIfAbsent(Project(s.workingDirectory ?? fallback), () => [])
        .add(s);
  }
  for (final list in groups.values) {
    list.sort((a, b) => b.lastActive.compareTo(a.lastActive));
  }
  DateTime latest(List<Session> list) =>
      list.isEmpty ? DateTime(0) : list.first.lastActive;
  return groups.entries.map((e) => (e.key, e.value)).toList()
    ..sort((a, b) => latest(b.$2).compareTo(latest(a.$2)));
}

String relativeTime(DateTime time, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(time);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inHours < 1) return '${diff.inMinutes}m';
  if (diff.inDays < 1) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return '${(diff.inDays / 7).floor()}w';
}

@RoutePage(name: 'HomeRoute')
class HomePanel extends ConsumerWidget {
  final Color containerColor;
  const HomePanel({super.key, required this.containerColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        border: Border(right: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The width animates between the rail and the full sidebar; switch
          // layouts only once there is room for the wide one.
          final wide = constraints.maxWidth >= 200;
          return ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: wide ? constraints.maxWidth : 72,
              maxWidth: wide ? constraints.maxWidth : 72,
              child: SafeArea(
                child: wide ? const _WideSidebar() : const _Rail(),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WideSidebar extends ConsumerWidget {
  const _WideSidebar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final terminal = ref.watch(terminalProvider);
    final projects = ref.watch(projectsProvider);
    final groups = groupSessionsByProject([
      for (final s in terminal.sessions)
        // The open session always shows, even before its first prompt:
        // the sidebar says where you are.
        if (!s.isBlank || s.id == terminal.activeSessionId) s,
    ], projects);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The window's own controls sit at the left of this bar; the rest of
        // it moves the window.
        WindowDragArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(80, 12, 10, 0),
            child: SizedBox(
              height: 36,
              child: Row(
                children: [
                  const Spacer(),
                  _IconAction(
                    icon: DeckGlyph.sidebar,
                    tooltip: 'Collapse sidebar',
                    on: true,
                    onTap: () =>
                        ref.read(layoutProvider.notifier).toggleSidebar(),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: _SidebarRow(
            onTap: () => ref
                .read(terminalProvider.notifier)
                .createSession('New session'),
            child: Row(
              children: [
                DeckIcon(
                  DeckGlyph.plus,
                  size: 16,
                  color: colorScheme.onSurface,
                ),
                const SizedBox(width: 10),
                Text(
                  'New session',
                  style: AppType.sans(
                    size: 13,
                    weight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                _Hint('⌘N', color: colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 10, 4),
          child: Row(
            children: [
              Text(
                'Projects',
                style: AppType.sans(
                  size: 12,
                  weight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
              ),
              const Spacer(),
              _IconAction(
                icon: DeckGlyph.folderPlus,
                tooltip: 'Add a project folder',
                size: 15,
                onTap: () => addProjectAndStart(ref),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
            children: [
              for (final (project, sessions) in groups)
                _ProjectGroup(
                  key: ValueKey(project.path),
                  project: project,
                  sessions: sessions,
                  activeSessionId: terminal.activeSessionId,
                ),
              // Nothing yet: one plain way in.
              if (groups.isEmpty)
                _SidebarRow(
                  onTap: () => addProjectAndStart(ref),
                  child: Row(
                    children: [
                      DeckIcon(
                        DeckGlyph.folderPlus,
                        size: 15,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Open a folder',
                        style: AppType.sans(
                          size: 13,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Divider(height: 1, color: colorScheme.outlineVariant),
        const _Footer(),
      ],
    );
  }
}

class _ProjectGroup extends ConsumerStatefulWidget {
  final Project project;
  final List<Session> sessions;
  final String activeSessionId;

  const _ProjectGroup({
    super.key,
    required this.project,
    required this.sessions,
    required this.activeSessionId,
  });

  @override
  ConsumerState<_ProjectGroup> createState() => _ProjectGroupState();
}

class _ProjectGroupState extends ConsumerState<_ProjectGroup> {
  static const _visible = 5;
  bool _collapsed = false;
  bool _showAll = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final branch = ref.watch(projectBranchProvider(widget.project.path)).value;
    final sessions = widget.sessions;
    final shown = _showAll ? sessions : sessions.take(_visible).toList();
    final hasActive = sessions.any((s) => s.id == widget.activeSessionId);

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: Tooltip(
              message: widget.project.shortPath,
              waitDuration: const Duration(milliseconds: 700),
              child: _SidebarRow(
                height: 30,
                onTap: () => setState(() => _collapsed = !_collapsed),
                child: Row(
                  children: [
                    // The project's own icon; on hover it turns into the
                    // fold chevron, as in Codex.
                    SizedBox.square(
                      dimension: 18,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 120),
                        child: _hovered
                            ? AnimatedRotation(
                                key: const ValueKey('chevron'),
                                turns: _collapsed ? 0 : 0.25,
                                duration: const Duration(milliseconds: 160),
                                curve: Curves.easeOutCubic,
                                child: DeckIcon(
                                  DeckGlyph.chevronRight,
                                  size: 16,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              )
                            : ProjectIcon(
                                key: const ValueKey('icon'),
                                project: widget.project,
                                size: 18,
                              ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    // The name gets what it needs; the branch gets the rest
                    // and fades out rather than ending in "…". On hover the
                    // + floats over the end of the row.
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerRight,
                        children: [
                          LayoutBuilder(
                            builder: (context, box) => Row(
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: branch == null
                                        ? box.maxWidth
                                        : box.maxWidth * 0.65,
                                  ),
                                  child: Text(
                                    widget.project.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.sans(
                                      size: 13,
                                      weight: FontWeight.w600,
                                      color: hasActive
                                          ? colorScheme.onSurface
                                          : colorScheme.onSurface.withValues(
                                              alpha: 0.82,
                                            ),
                                    ),
                                  ),
                                ),
                                if (branch != null) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: AnimatedOpacity(
                                      opacity: _hovered ? 0.35 : 1,
                                      duration: const Duration(
                                        milliseconds: 120,
                                      ),
                                      child: Text(
                                        branch,
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.fade,
                                        style: AppType.mono(
                                          size: 10.5,
                                          color: colorScheme.onSurfaceVariant
                                              .withValues(alpha: 0.6),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IgnorePointer(
                            ignoring: !_hovered,
                            child: AnimatedOpacity(
                              opacity: _hovered ? 1 : 0,
                              duration: const Duration(milliseconds: 120),
                              child: _IconAction(
                                icon: DeckGlyph.plus,
                                tooltip:
                                    'New session in ${widget.project.name}',
                                size: 13,
                                onTap: () => ref
                                    .read(terminalProvider.notifier)
                                    .createSession(
                                      'New session',
                                      workingDirectory: widget.project.path,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _collapsed
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (sessions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(37, 4, 8, 6),
                          child: Text(
                            'No sessions yet',
                            style: AppType.sans(
                              size: 12,
                              color: colorScheme.onSurfaceVariant.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                        ),
                      for (final s in shown)
                        _SessionRow(
                          key: ValueKey(s.id),
                          session: s,
                          isActive: s.id == widget.activeSessionId,
                        ),
                      if (sessions.length > _visible)
                        _SidebarRow(
                          height: 28,
                          onTap: () => setState(() => _showAll = !_showAll),
                          child: Padding(
                            padding: const EdgeInsets.only(left: 27),
                            child: Text(
                              _showAll
                                  ? 'Show less'
                                  : '${sessions.length - _visible} more',
                              style: AppType.sans(
                                size: 12,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends ConsumerStatefulWidget {
  final Session session;
  final bool isActive;

  const _SessionRow({super.key, required this.session, required this.isActive});

  @override
  ConsumerState<_SessionRow> createState() => _SessionRowState();
}

class _SessionRowState extends ConsumerState<_SessionRow> {
  bool _hovered = false;
  bool _editing = false;
  late final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startRename() {
    _controller.text = widget.session.displayTitle;
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  Future<void> _showMenu(Offset at) async {
    final colorScheme = Theme.of(context).colorScheme;
    final canClose =
        !widget.session.isBlank ||
        ref.read(terminalProvider).sessions.length > 1;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(at.dx, at.dy, at.dx, at.dy),
      color: colorScheme.surfaceContainerHigh,
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
      items: [
        _menuItem('rename', 'Rename', colorScheme),
        if (canClose) _menuItem('close', 'Close', colorScheme),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case 'rename':
        _startRename();
      case 'close':
        ref.read(terminalProvider.notifier).closeSession(widget.session.id);
    }
  }

  PopupMenuItem<String> _menuItem(
    String value,
    String label,
    ColorScheme colorScheme,
  ) => PopupMenuItem(
    value: value,
    height: 32,
    child: Text(
      label,
      style: AppType.sans(size: 13, color: colorScheme.onSurface),
    ),
  );

  void _finishRename() {
    ref
        .read(terminalProvider.notifier)
        .renameSession(widget.session.id, _controller.text);
    setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final session = widget.session;
    final isActive = widget.isActive;
    final needsYou = session.pendingPermission != null;
    final working = !needsYou && session.statusMessage != null;
    final canClose = ref.watch(
      terminalProvider.select(
        (s) => s.sessions.length > 1 || !widget.session.isBlank,
      ),
    );
    final textColor = isActive
        ? colorScheme.onSurface
        : colorScheme.onSurface.withValues(alpha: 0.72);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onSecondaryTapUp: (details) => _showMenu(details.globalPosition),
        child: _SidebarRow(
          height: 32,
          selected: isActive,
          onTap: () =>
              ref.read(terminalProvider.notifier).switchSession(session.id),
          child: Row(
            children: [
              SizedBox(
                width: 27,
                child: Center(
                  child: needsYou
                      ? const _StatusDot(color: CardVisuals.inkRed, pulse: true)
                      : working
                      ? _StatusDot(color: colorScheme.onSurface, pulse: true)
                      : null,
                ),
              ),
              Expanded(
                child: _editing
                    ? TextField(
                        controller: _controller,
                        focusNode: _focus,
                        style: AppType.sans(
                          size: 13,
                          color: colorScheme.onSurface,
                        ),
                        cursorWidth: 1.5,
                        decoration: const InputDecoration.collapsed(
                          hintText: 'Session name',
                        ),
                        onSubmitted: (_) => _finishRename(),
                        onTapOutside: (_) => _finishRename(),
                      )
                    : Text(
                        // Matches the title bar until the first prompt
                        // names it.
                        session.displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.sans(
                          size: 13,
                          weight: isActive ? FontWeight.w500 : FontWeight.w400,
                          color: textColor,
                        ),
                      ),
              ),
              const SizedBox(width: 6),
              if (_hovered && canClose && !_editing)
                _IconAction(
                  icon: DeckGlyph.close,
                  tooltip: 'Close session',
                  size: 12,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    ref
                        .read(terminalProvider.notifier)
                        .closeSession(session.id);
                  },
                )
              else
                Text(
                  needsYou ? 'needs you' : relativeTime(session.lastActive),
                  style: AppType.mono(
                    size: 10.5,
                    color: needsYou
                        ? const Color(0xFFE8857D)
                        : colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
                  ),
                ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

void _showSidebarDialog(BuildContext context, Widget screen) {
  showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(width: 520, height: 460, child: screen),
    ),
  );
}

class _Footer extends ConsumerWidget {
  const _Footer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final profile = ref.watch(profileProvider).activeProfile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Row(
        children: [
          Expanded(
            child: _SidebarRow(
              height: 34,
              onTap: () => showProfileSheet(context, ref),
              child: Row(
                children: [
                  DeckIcon(
                    DeckGlyph.person,
                    size: 17,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      profile?.name ?? 'Default profile',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.sans(
                        size: 12.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (ref.watch(
            terminalProvider.select((s) => s.closedSessions.isNotEmpty),
          ))
            _IconAction(
              icon: DeckGlyph.clock,
              tooltip: 'Closed sessions',
              onTap: () => _showSidebarDialog(context, const HistoryScreen()),
            ),
          _IconAction(
            icon: DeckGlyph.usage,
            tooltip: 'Usage',
            onTap: () => _showSidebarDialog(context, const UsageScreen()),
          ),
          _IconAction(
            icon: DeckGlyph.keyboard,
            tooltip: 'Keyboard shortcuts  ⌘?',
            onTap: () => KeyboardShortcutsDialog.show(context),
          ),
          _IconAction(
            icon: DeckGlyph.sliders,
            tooltip: 'Settings  ⌘,',
            onTap: () => showSettingsDialog(context),
          ),
        ],
      ),
    );
  }
}

/// The collapsed sidebar: just the controls. The top bar says where you
/// are, so the rail doesn't list sessions or projects.
class _Rail extends ConsumerWidget {
  const _Rail();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        // Collapsed, the rail is just wide enough for the window controls:
        // they keep the top strip to themselves, and it moves the window.
        const WindowDragArea(
          child: SizedBox(height: 54, width: double.infinity),
        ),
        _IconAction(
          icon: DeckGlyph.sidebar,
          tooltip: 'Expand sidebar',
          onTap: () => ref.read(layoutProvider.notifier).toggleSidebar(),
        ),
        const SizedBox(height: 6),
        _IconAction(
          icon: DeckGlyph.plus,
          tooltip: 'New session  ⌘N',
          onTap: () =>
              ref.read(terminalProvider.notifier).createSession('New session'),
        ),
        _IconAction(
          icon: DeckGlyph.folderPlus,
          tooltip: 'Add a project folder',
          onTap: () => addProjectAndStart(ref),
        ),
        const Spacer(),
        _IconAction(
          icon: DeckGlyph.person,
          tooltip: 'Agent profile',
          onTap: () => showProfileSheet(context, ref),
        ),
        _IconAction(
          icon: DeckGlyph.usage,
          tooltip: 'Usage',
          onTap: () => _showSidebarDialog(context, const UsageScreen()),
        ),
        if (ref.watch(
          terminalProvider.select((s) => s.closedSessions.isNotEmpty),
        ))
          _IconAction(
            icon: DeckGlyph.clock,
            tooltip: 'Closed sessions',
            onTap: () => _showSidebarDialog(context, const HistoryScreen()),
          ),
        _IconAction(
          icon: DeckGlyph.keyboard,
          tooltip: 'Keyboard shortcuts  ⌘?',
          onTap: () => KeyboardShortcutsDialog.show(context),
        ),
        _IconAction(
          icon: DeckGlyph.sliders,
          tooltip: 'Settings',
          onTap: () => showSettingsDialog(context),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// A sidebar row with hover and selected fills.
class _SidebarRow extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool selected;
  final double height;

  const _SidebarRow({
    required this.child,
    required this.onTap,
    this.selected = false,
    this.height = 36,
  });

  @override
  State<_SidebarRow> createState() => _SidebarRowState();
}

class _SidebarRowState extends State<_SidebarRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final fill = widget.selected
        ? onSurface.withValues(alpha: 0.085)
        : _hovered
        ? onSurface.withValues(alpha: 0.045)
        : Colors.transparent;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DeckButton(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(5),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _IconAction extends StatefulWidget {
  final DeckGlyph icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  /// Draws the icon filled, for a toggle that is on.
  final bool on;

  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 17,
    this.on = false,
  });

  @override
  State<_IconAction> createState() => _IconActionState();
}

class _IconActionState extends State<_IconAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: DeckButton(
          label: widget.tooltip,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _hovered
                  ? colorScheme.onSurface.withValues(alpha: 0.07)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(5),
            ),
            child: DeckIcon(
              widget.icon,
              size: widget.size,
              fill: widget.on ? 1 : 0,
              color: _hovered
                  ? colorScheme.onSurface
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;
  final Color color;
  const _Hint(this.text, {required this.color});

  @override
  Widget build(BuildContext context) =>
      KeyCaps(text, size: 15, color: color.withValues(alpha: 0.7));
}

class _StatusDot extends StatefulWidget {
  final Color color;
  final bool pulse;
  const _StatusDot({required this.color, this.pulse = false});

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    if (widget.pulse) _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(
        begin: 0.35,
        end: 1.0,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}

void showProfileSheet(BuildContext context, WidgetRef ref) {
  final colorScheme = Theme.of(context).colorScheme;
  final profileState = ref.read(profileProvider);

  showModalBottomSheet(
    context: context,
    backgroundColor: colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
    ),
    builder: (context) => Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'Agent profile',
              style: AppType.serif(
                size: 20,
                weight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final (id, name, prompt) in [
            (null, 'Default', null),
            for (final p in profileState.profiles)
              (p.id, p.name, p.systemPrompt),
          ])
            _SidebarRow(
              height: prompt == null ? 40 : 56,
              selected: id == profileState.activeProfileId,
              onTap: () {
                ref.read(profileProvider.notifier).setActive(id);
                Navigator.pop(context);
              },
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppType.sans(
                      size: 13.5,
                      weight: FontWeight.w500,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (prompt != null)
                    Text(
                      prompt,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.sans(
                        size: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
