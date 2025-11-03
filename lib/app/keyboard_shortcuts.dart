import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Keyboard shortcuts configuration for FlowCmd
class KeyboardShortcuts {
  // Search shortcuts
  static final searchFocus = LogicalKeyboardKey.keyF;
  static final clearSearch = LogicalKeyboardKey.escape;

  // Workflow shortcuts
  static final createWorkflow = LogicalKeyboardKey.keyN;
  static final importMakefile = LogicalKeyboardKey.keyM;
  static final browseTemplates = LogicalKeyboardKey.keyT;

  // Navigation shortcuts
  static final goHome = LogicalKeyboardKey.keyH;
  static final goSettings = LogicalKeyboardKey.keyS;

  // Other shortcuts
  static final quickSearch = LogicalKeyboardKey.keyK;
  static final toggleTheme = LogicalKeyboardKey.keyD;
  static final refreshWorkflows = LogicalKeyboardKey.keyR;

  /// Get human-readable shortcut description
  static String getShortcutDescription(LogicalKeyboardKey key) {
    final isWindows = _isWindows();
    final modifierText = isWindows ? 'Ctrl' : 'Cmd';

    if (key == searchFocus) return '$modifierText + F - Search workflows';
    if (key == clearSearch) return 'Esc - Clear search';
    if (key == createWorkflow) return '$modifierText + N - New workflow';
    if (key == importMakefile) return '$modifierText + M - Import Makefile';
    if (key == browseTemplates) return '$modifierText + T - Browse templates';
    if (key == goHome) return '$modifierText + H - Go home';
    if (key == goSettings) return '$modifierText + S - Settings';
    if (key == quickSearch) return '$modifierText + K - Quick search';
    if (key == toggleTheme) return '$modifierText + D - Toggle theme';
    if (key == refreshWorkflows) return '$modifierText + R - Refresh';

    return 'Unknown';
  }

  /// Check if current platform is Windows
  static bool _isWindows() {
    return Theme.of(_navigationKey.currentContext!).platform ==
        TargetPlatform.windows;
  }

  /// Global navigation key for context access
  static final GlobalKey<NavigatorState> _navigationKey =
      GlobalKey<NavigatorState>();
}

/// Keyboard shortcuts handler mixin
mixin KeyboardShortcutsHandler on State {
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  /// Handle keyboard events
  Future<void> handleKeyboardShortcut(
    RawKeyEvent event, {
    required VoidCallback onSearch,
    required VoidCallback onCreateWorkflow,
    required VoidCallback onImportMakefile,
    required VoidCallback onBrowseTemplates,
    required VoidCallback onRefresh,
    VoidCallback? onToggleTheme,
  }) async {
    if (event.isKeyPressed(KeyboardShortcuts.searchFocus)) {
      onSearch();
    } else if (event.isKeyPressed(KeyboardShortcuts.clearSearch)) {
      // Clear search is handled by escape key
      // This is context-specific and should be implemented where needed
    } else if (event.isKeyPressed(KeyboardShortcuts.createWorkflow)) {
      onCreateWorkflow();
    } else if (event.isKeyPressed(KeyboardShortcuts.importMakefile)) {
      onImportMakefile();
    } else if (event.isKeyPressed(KeyboardShortcuts.browseTemplates)) {
      onBrowseTemplates();
    } else if (event.isKeyPressed(KeyboardShortcuts.refreshWorkflows)) {
      onRefresh();
    } else if (event.isKeyPressed(KeyboardShortcuts.toggleTheme) &&
        onToggleTheme != null) {
      onToggleTheme();
    }
  }

  /// Determine if a key combination is pressed
  bool _isPressed(LogicalKeyboardKey key) {
    return HardwareKeyboard.instance.isLogicalKeyPressed(key);
  }
}

/// Extension for easier key checking
extension RawKeyEventExtension on RawKeyEvent {
  /// Check if a specific key is pressed with Ctrl/Cmd modifier
  bool isKeyPressed(LogicalKeyboardKey key) {
    if (logicalKey != key) return false;

    final isCtrlPressed = isControlPressed || isMetaPressed;
    return isCtrlPressed;
  }

  /// Check if modifier keys are pressed
  bool get isControlPressed =>
      HardwareKeyboard.instance.isLogicalKeyPressed(LogicalKeyboardKey.control);

  bool get isShiftPressed =>
      HardwareKeyboard.instance.isLogicalKeyPressed(LogicalKeyboardKey.shift);

  bool get isAltPressed =>
      HardwareKeyboard.instance.isLogicalKeyPressed(LogicalKeyboardKey.alt);

  bool get isMetaPressed =>
      HardwareKeyboard.instance.isLogicalKeyPressed(LogicalKeyboardKey.meta);
}

/// Shortcuts help overlay widget
class ShortcutsHelpOverlay extends StatelessWidget {
  final VoidCallback onClose;

  const ShortcutsHelpOverlay({
    required this.onClose,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: 500,
        height: 600,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    'Keyboard Shortcuts',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildShortcutSection(context, 'Workflows', [
                    KeyboardShortcuts.getShortcutDescription(
                        KeyboardShortcuts.createWorkflow),
                    KeyboardShortcuts.getShortcutDescription(
                        KeyboardShortcuts.importMakefile),
                    KeyboardShortcuts.getShortcutDescription(
                        KeyboardShortcuts.browseTemplates),
                    KeyboardShortcuts.getShortcutDescription(
                        KeyboardShortcuts.refreshWorkflows),
                  ]),
                  const SizedBox(height: 16),
                  _buildShortcutSection(context, 'Search', [
                    KeyboardShortcuts.getShortcutDescription(
                        KeyboardShortcuts.searchFocus),
                    KeyboardShortcuts.getShortcutDescription(
                        KeyboardShortcuts.clearSearch),
                  ]),
                  const SizedBox(height: 16),
                  _buildShortcutSection(context, 'Other', [
                    KeyboardShortcuts.getShortcutDescription(
                        KeyboardShortcuts.toggleTheme),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutSection(
    BuildContext context,
    String title,
    List<String> shortcuts,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        ...shortcuts.map(
          (shortcut) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              shortcut,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
      ],
    );
  }
}
