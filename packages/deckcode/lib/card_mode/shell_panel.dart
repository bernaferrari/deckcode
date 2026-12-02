import 'dart:io';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/theme/app_type.dart';
import 'card_hand.dart';
import 'card_visuals.dart';
import 'shell_provider.dart';

/// The terminal at the side of the table. Any finished command can be pinned
/// to the hand as a Context card, or handed to the agent when it fails.
class ShellPanel extends ConsumerStatefulWidget {
  final FocusNode focusNode;
  final ValueChanged<ShellEntry> onPin;
  final ValueChanged<ShellEntry> onAskAgent;

  const ShellPanel({
    super.key,
    required this.focusNode,
    required this.onPin,
    required this.onAskAgent,
  });

  @override
  ConsumerState<ShellPanel> createState() => _ShellPanelState();
}

class _ShellPanelState extends ConsumerState<ShellPanel> {
  static const _failInk = Color(0xFFE8857D);

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _pinned = <int>{};
  int _historyIndex = -1;
  String _pendingInput = '';

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _input.text.trim();
    if (text.isEmpty || ref.read(shellProvider).isRunning) {
      widget.focusNode.requestFocus();
      return;
    }
    _pendingInput = '';
    _input.clear();
    _historyIndex = -1;
    ref.read(shellControllerProvider).run(text);
    widget.focusNode.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final commands = ref
        .read(shellProvider)
        .entries
        .map((e) => e.command)
        .toList()
        .reversed
        .toList();
    if (event.logicalKey == LogicalKeyboardKey.arrowUp && commands.isNotEmpty) {
      if (_historyIndex < 0) _pendingInput = _input.text;
      _historyIndex = (_historyIndex + 1).clamp(0, commands.length - 1);
      _setInput(commands[_historyIndex]);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (_historyIndex < 0 || commands.isEmpty) return KeyEventResult.handled;
      _historyIndex = (_historyIndex - 1).clamp(-1, commands.length - 1);
      _setInput(_historyIndex < 0 ? _pendingInput : commands[_historyIndex]);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyC &&
        HardwareKeyboard.instance.isControlPressed) {
      ref.read(shellControllerProvider).stop();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      ref.read(shellControllerProvider).close();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _setInput(String text) {
    _input.text = text;
    _input.selection = TextSelection.collapsed(offset: text.length);
  }

  String _shortCwd(String cwd) {
    final parts = cwd.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.length <= 2) return cwd;
    return '…/${parts.sublist(parts.length - 2).join('/')}';
  }

  @override
  Widget build(BuildContext context) {
    final shell = ref.watch(shellProvider);

    ref.listen(
      shellProvider.select(
        (s) => (s.entries.length, s.entries.lastOrNull?.output.length),
      ),
      (_, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
      },
    );

    return Container(
      decoration: BoxDecoration(
        color: CardVisuals.pocket,
        borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Text(
                  'Terminal',
                  style: AppType.serif(
                    size: 16,
                    weight: FontWeight.w600,
                    color: CardVisuals.chalk,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _FolderLink(
                      path: shell.cwd,
                      label: _shortCwd(shell.cwd),
                    ),
                  ),
                ),
                if (shell.entries.isNotEmpty && !shell.isRunning)
                  TableLink(
                    label: 'Clear',
                    onTap: ref.read(shellControllerProvider).clear,
                  ),
                const SizedBox(width: 4),
                TableCloseButton(
                  size: 28,
                  onTap: ref.read(shellControllerProvider).close,
                ),
              ],
            ),
          ),
          Container(height: 1, color: CardVisuals.rule),
          Expanded(
            child: shell.entries.isEmpty
                ? _buildEmpty()
                : SelectionArea(
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      itemCount: shell.entries.length,
                      itemBuilder: (context, i) =>
                          _buildEntry(shell.entries[i]),
                    ),
                  ),
          ),
          Container(height: 1, color: CardVisuals.rule),
          Focus(
            onKeyEvent: _onKey,
            skipTraversal: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
              child: Row(
                children: [
                  Text(
                    r'$',
                    style: AppType.mono(
                      size: 12.5,
                      color: CardVisuals.chalkFaint,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      focusNode: widget.focusNode,
                      cursorColor: CardVisuals.chalk,
                      cursorWidth: 7,
                      cursorHeight: 15,
                      style: AppType.mono(size: 12.5, color: CardVisuals.chalk),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 11,
                        ),
                        hintText: shell.isRunning
                            ? 'Command running…'
                            : 'Enter a command',
                        hintStyle: AppType.mono(
                          size: 12.5,
                          color: CardVisuals.chalkMuted,
                        ),
                      ),
                      onChanged: (_) => _historyIndex = -1,
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    Widget line(String cmd, String what) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTap: () {
          _setInput(cmd);
          widget.focusNode.requestFocus();
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: cmd.padRight(18),
                  style: AppType.mono(
                    size: 11.5,
                    color: CardVisuals.chalkMuted,
                  ),
                ),
                TextSpan(
                  text: what,
                  style: AppType.sans(
                    size: 11.5,
                    color: CardVisuals.chalkFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Run anything. Pin the output to your hand and it plays as context; '
            'when a command fails, hand it to the agent.',
            style: AppType.sans(
              size: 12,
              height: 1.5,
              color: CardVisuals.chalkMuted,
            ),
          ),
          const SizedBox(height: 16),
          line('git status -sb', 'what changed'),
          line('flutter test', 'run the suite'),
          line('rg TODO', 'find loose ends'),
        ],
      ),
    );
  }

  Widget _buildEntry(ShellEntry entry) {
    final output = entry.output.trimRight();
    final pinned = _pinned.contains(entry.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: r'$ ',
                  style: AppType.mono(size: 12, color: CardVisuals.chalkFaint),
                ),
                TextSpan(
                  text: entry.command,
                  style: AppType.mono(
                    size: 12,
                    weight: FontWeight.w500,
                    color: CardVisuals.chalk,
                  ),
                ),
              ],
            ),
          ),
          if (output.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              output,
              style: AppType.mono(
                size: 11.5,
                height: 1.45,
                color: CardVisuals.chalkMuted,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              if (entry.isRunning) ...[
                SizedBox(
                  width: 9,
                  height: 9,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.3,
                    color: CardVisuals.chalkMuted,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'running',
                  style: AppType.mono(
                    size: 10.5,
                    color: CardVisuals.chalkFaint,
                  ),
                ),
                const Spacer(),
                TableLink(
                  label: 'Stop',
                  size: 11.5,
                  onTap: ref.read(shellControllerProvider).stop,
                ),
              ] else ...[
                Text(
                  'exit ${entry.exitCode}  ·  ${_formatElapsed(entry.elapsed)}',
                  style: AppType.mono(
                    size: 10.5,
                    color: entry.failed ? _failInk : CardVisuals.chalkFaint,
                  ),
                ),
                const Spacer(),
                TableLink(
                  label: pinned ? 'Pinned' : 'Pin to hand',
                  size: 11.5,
                  onTap: pinned
                      ? null
                      : () {
                          setState(() => _pinned.add(entry.id));
                          widget.onPin(entry);
                        },
                ),
                if (entry.failed)
                  TableLink(
                    label: 'Ask agent to fix',
                    size: 11.5,
                    onTap: () => widget.onAskAgent(entry),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatElapsed(Duration? d) {
    if (d == null) return '';
    if (d.inMilliseconds < 1000) return '${d.inMilliseconds}ms';
    return '${(d.inMilliseconds / 1000).toStringAsFixed(1)}s';
  }
}

/// The shell's folder; opens it in Finder.
class _FolderLink extends StatefulWidget {
  final String path;
  final String label;
  const _FolderLink({required this.path, required this.label});

  @override
  State<_FolderLink> createState() => _FolderLinkState();
}

class _FolderLinkState extends State<_FolderLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = _hovered ? CardVisuals.chalk : CardVisuals.chalkFaint;
    return Tooltip(
      message: 'Show in Finder',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: () => Process.run('open', [widget.path]),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: CardVisuals.chalk.withValues(alpha: _hovered ? 0.07 : 0),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DeckIcon(DeckGlyph.folder, size: 13, color: color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.mono(size: 10.5, color: color),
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
