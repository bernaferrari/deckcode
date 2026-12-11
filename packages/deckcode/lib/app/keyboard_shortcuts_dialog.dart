import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/app/keyboard_shortcuts.dart';

/// Dialog showing all available keyboard shortcuts
class KeyboardShortcutsDialog extends StatelessWidget {
  const KeyboardShortcutsDialog({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const KeyboardShortcutsDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Dialog(
      backgroundColor: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CardVisuals.dialogRadius),
        side: BorderSide(color: CardVisuals.panelEdge),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 500),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DeckIcon(
                    DeckGlyph.keyboard,
                    size: 20,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Keyboard shortcuts',
                    style: TextStyle(
                      fontFamily: 'PlexSans',
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Close keyboard shortcuts',
                    icon: const DeckIcon(DeckGlyph.close, size: 18),
                    onPressed: () => Navigator.pop(context),
                    iconSize: 20,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              Expanded(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _buildSection(context, 'At the table', [
                      (
                        'Select suggested hand',
                        'Stage a suggestion without sending it',
                        const SingleActivator(LogicalKeyboardKey.space),
                      ),
                      (
                        'Play hand or send',
                        'Send the selected cards or typed prompt',
                        const SingleActivator(LogicalKeyboardKey.enter),
                      ),
                      (
                        'Steer',
                        'Interrupt the current turn with this prompt',
                        const SingleActivator(
                          LogicalKeyboardKey.enter,
                          meta: true,
                        ),
                      ),
                      (
                        'Stop or clear',
                        'Stop the current turn, or clear selected cards when idle',
                        const SingleActivator(LogicalKeyboardKey.escape),
                      ),
                    ]),
                    _buildSection(context, 'Cards and terminal', [
                      (
                        'Load a saved hand',
                        'Use ⌘1 through ⌘9 in deck menu order',
                        const SingleActivator(
                          LogicalKeyboardKey.digit1,
                          meta: true,
                        ),
                      ),
                      (
                        'Open project',
                        'Select a folder and an agent',
                        const SingleActivator(
                          LogicalKeyboardKey.keyO,
                          meta: true,
                        ),
                      ),
                      (
                        'Search cards',
                        'Use ↑ and ↓ to choose, Enter to add',
                        const SingleActivator(
                          LogicalKeyboardKey.keyP,
                          meta: true,
                        ),
                      ),
                      (
                        'Preview requests',
                        'Inspect this hand before sending',
                        const SingleActivator(
                          LogicalKeyboardKey.keyP,
                          meta: true,
                          shift: true,
                        ),
                      ),
                      (
                        'Open deck',
                        'Find a card to add to your hand',
                        const SingleActivator(LogicalKeyboardKey.keyB),
                      ),
                      (
                        'Redraw hand',
                        'Draw a new set of cards',
                        const SingleActivator(LogicalKeyboardKey.keyR),
                      ),
                      (
                        'Open terminal',
                        'Open or close the project terminal',
                        const SingleActivator(
                          LogicalKeyboardKey.backquote,
                          meta: true,
                        ),
                      ),
                      (
                        'New line',
                        'Add a line while writing a prompt',
                        const SingleActivator(
                          LogicalKeyboardKey.enter,
                          shift: true,
                        ),
                      ),
                    ]),
                    _buildSection(context, 'Sessions', [
                      allShortcuts[0], // New Session
                      allShortcuts[1], // Close Session
                    ]),
                    _buildSection(context, 'Navigation', [
                      allShortcuts[2], // Settings
                      allShortcuts[3], // Toggle Sidebar
                      allShortcuts[4], // Prev Session
                      allShortcuts[5], // Next Session
                    ]),
                    _buildSection(context, 'Input', [
                      allShortcuts[6], // Focus Input
                      allShortcuts[7], // Slash Commands
                      allShortcuts[8], // Clear Input
                    ]),
                    _buildSection(context, 'Quick actions', [
                      allShortcuts[9], // Review
                      allShortcuts[10], // Compact
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(
    BuildContext context,
    String title,
    List<(String, String, SingleActivator)> shortcuts,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'PlexSans',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colorScheme.primary,
              letterSpacing: 0.5,
            ),
          ),
        ),
        ...shortcuts.map((s) => _buildShortcutRow(context, s.$1, s.$2, s.$3)),
      ],
    );
  }

  Widget _buildShortcutRow(
    BuildContext context,
    String name,
    String description,
    SingleActivator shortcut,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontFamily: 'PlexSans',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    fontFamily: 'PlexSans',
                    fontSize: 11,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Text(
              AppShortcuts.format(shortcut),
              style: TextStyle(
                fontFamily: 'PlexMono',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
