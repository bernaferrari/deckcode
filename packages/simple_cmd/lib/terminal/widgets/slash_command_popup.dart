import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Data class for slash commands
class SlashCommand {
  final String command;
  final String description;
  final IconData icon;

  const SlashCommand({
    required this.command,
    required this.description,
    required this.icon,
  });
}

/// Available slash commands
const List<SlashCommand> slashCommands = [
  SlashCommand(
    command: '/connect',
    description: 'Connect to an agent (claude, codex, gemini)',
    icon: Icons.cable_rounded,
  ),
  SlashCommand(
    command: '/new',
    description: 'Start a new chat session',
    icon: Icons.add_circle_outline_rounded,
  ),
  SlashCommand(
    command: '/init',
    description: 'Create AGENTS.md with instructions',
    icon: Icons.description_outlined,
  ),
  SlashCommand(
    command: '/review',
    description: 'Ask agent to review current changes',
    icon: Icons.rate_review_outlined,
  ),
  SlashCommand(
    command: '/compact',
    description: 'Summarize conversation to save context',
    icon: Icons.compress_rounded,
  ),
  SlashCommand(
    command: '/mcp',
    description: 'List available tools',
    icon: Icons.build_outlined,
  ),
  SlashCommand(
    command: '/feedback',
    description: 'Send feedback or logs',
    icon: Icons.feedback_outlined,
  ),
  SlashCommand(
    command: '/help',
    description: 'Show all available commands',
    icon: Icons.help_outline_rounded,
  ),
];

/// Popup overlay for slash command autocomplete
class SlashCommandPopup extends StatefulWidget {
  final String filter;
  final ValueChanged<String> onSelect;
  final VoidCallback onDismiss;

  const SlashCommandPopup({
    super.key,
    required this.filter,
    required this.onSelect,
    required this.onDismiss,
  });

  @override
  State<SlashCommandPopup> createState() => _SlashCommandPopupState();
}

class _SlashCommandPopupState extends State<SlashCommandPopup> {
  int _selectedIndex = 0;
  late List<SlashCommand> _filteredCommands;

  @override
  void initState() {
    super.initState();
    _updateFiltered();
  }

  @override
  void didUpdateWidget(SlashCommandPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filter != widget.filter) {
      _updateFiltered();
    }
  }

  void _updateFiltered() {
    final query = widget.filter.toLowerCase().replaceFirst('/', '');
    _filteredCommands = slashCommands
        .where(
          (cmd) =>
              cmd.command.toLowerCase().contains(query) ||
              cmd.description.toLowerCase().contains(query),
        )
        .toList();
    _selectedIndex = 0;
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _selectedIndex = (_selectedIndex + 1) % _filteredCommands.length;
      });
    } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() {
        _selectedIndex =
            (_selectedIndex - 1 + _filteredCommands.length) %
            _filteredCommands.length;
      });
    } else if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.tab) {
      if (_filteredCommands.isNotEmpty) {
        widget.onSelect(_filteredCommands[_selectedIndex].command);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onDismiss();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_filteredCommands.isEmpty) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;

    return KeyboardListener(
      focusNode: FocusNode(),
      onKeyEvent: _handleKeyEvent,
      child: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(6),
        color: colorScheme.surfaceContainer,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300, maxWidth: 400),
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: _filteredCommands.length,
            itemBuilder: (context, index) {
              final cmd = _filteredCommands[index];
              final isSelected = index == _selectedIndex;

              return InkWell(
                onTap: () => widget.onSelect(cmd.command),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  color: isSelected
                      ? colorScheme.primaryContainer.withValues(alpha: 0.5)
                      : Colors.transparent,
                  child: Row(
                    children: [
                      Icon(
                        cmd.icon,
                        size: 20,
                        color: isSelected
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cmd.command,
                              style: TextStyle(
                                fontFamily: 'PlexMono',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              cmd.description,
                              style: TextStyle(
                                fontFamily: 'PlexSans',
                                fontSize: 12,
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
            },
          ),
        ),
      ),
    );
  }
}
