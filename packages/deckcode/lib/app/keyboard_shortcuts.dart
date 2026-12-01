import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keyboard shortcuts configuration for the app
class AppShortcuts {
  // Session Management
  static const newSession = SingleActivator(
    LogicalKeyboardKey.keyN,
    meta: true,
  );
  static const closeSession = SingleActivator(
    LogicalKeyboardKey.keyW,
    meta: true,
  );

  // Navigation
  static const settings = SingleActivator(LogicalKeyboardKey.comma, meta: true);
  static const toggleSidebar = SingleActivator(
    LogicalKeyboardKey.keyB,
    meta: true,
  );
  static const prevSession = SingleActivator(
    LogicalKeyboardKey.bracketLeft,
    meta: true,
  );
  static const nextSession = SingleActivator(
    LogicalKeyboardKey.bracketRight,
    meta: true,
  );

  // Input
  static const focusInput = SingleActivator(
    LogicalKeyboardKey.keyL,
    meta: true,
  );
  static const slashCommand = SingleActivator(
    LogicalKeyboardKey.slash,
    meta: true,
  );
  static const clearInput = SingleActivator(
    LogicalKeyboardKey.keyK,
    meta: true,
  );

  // Quick Actions
  static const review = SingleActivator(
    LogicalKeyboardKey.keyR,
    meta: true,
    shift: true,
  );
  static const compact = SingleActivator(
    LogicalKeyboardKey.keyC,
    meta: true,
    shift: true,
  );

  /// Returns a formatted string for displaying the shortcut
  static String format(SingleActivator shortcut) {
    final parts = <String>[];
    if (shortcut.meta) parts.add('⌘');
    if (shortcut.shift) parts.add('⇧');
    if (shortcut.alt) parts.add('⌥');
    if (shortcut.control) parts.add('⌃');

    // Convert key to readable format
    final keyLabel = shortcut.trigger.keyLabel;
    if (keyLabel.isNotEmpty) {
      parts.add(keyLabel.toUpperCase());
    } else {
      // Handle special keys
      switch (shortcut.trigger) {
        case LogicalKeyboardKey.comma:
          parts.add(',');
          break;
        case LogicalKeyboardKey.slash:
          parts.add('/');
          break;
        case LogicalKeyboardKey.bracketLeft:
          parts.add('[');
          break;
        case LogicalKeyboardKey.bracketRight:
          parts.add(']');
          break;
        default:
          parts.add(shortcut.trigger.debugName ?? '?');
      }
    }

    return parts.join('');
  }
}

/// All available shortcuts with descriptions
final List<(String, String, SingleActivator)> allShortcuts = [
  ('New Session', 'Create a new chat session', AppShortcuts.newSession),
  (
    'Close Session',
    'Move this conversation to Closed sessions',
    AppShortcuts.closeSession,
  ),
  ('Settings', 'Open settings', AppShortcuts.settings),
  ('Toggle Sidebar', 'Show/hide sidebar', AppShortcuts.toggleSidebar),
  ('Previous Session', 'Switch to previous session', AppShortcuts.prevSession),
  ('Next Session', 'Switch to next session', AppShortcuts.nextSession),
  ('Focus Input', 'Focus the command input', AppShortcuts.focusInput),
  ('Slash Commands', 'Type a slash command', AppShortcuts.slashCommand),
  ('Clear Input', 'Clear the input field', AppShortcuts.clearInput),
  ('Review', 'Ask agent to review changes', AppShortcuts.review),
  ('Compact', 'Summarize conversation', AppShortcuts.compact),
];
