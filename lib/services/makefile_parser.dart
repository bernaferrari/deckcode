import 'package:dev_cleaner/data/action_model.dart';
import 'package:dev_cleaner/data/action_type.dart';
import 'package:dev_cleaner/data/home_group.dart';
import 'package:dev_cleaner/data/item_model.dart';
import 'package:dev_cleaner/data/notification_model.dart';
import 'package:dev_cleaner/tailwind_colors.dart';

/// Parses Makefile syntax and converts targets to FlowCmd workflows and actions.
class MakefileParser {
  /// Parse a Makefile content and return groups and items
  static ParseResult parseMakefile(String content) {
    final lines = content.split('\n');
    final List<HomeGroup> groups = [];
    final List<String> errors = [];

    String? currentTarget;
    final Map<String, List<String>> targets = {};
    final Map<String, String?> targetDocs = {};

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();

      // Skip empty lines and comments
      if (trimmed.isEmpty || trimmed.startsWith('#')) {
        // Store comment as doc for next target
        if (trimmed.startsWith('#') && i + 1 < lines.length) {
          final nextLine = lines[i + 1].trim();
          if (nextLine.contains(':') && !nextLine.startsWith('#')) {
            final targetName = nextLine.split(':').first.trim();
            targetDocs[targetName] = trimmed.replaceFirst('#', '').trim();
          }
        }
        continue;
      }

      // Parse target definition (e.g., "build:", "test:")
      if (trimmed.contains(':') &&
          !line.startsWith('\t') &&
          !line.startsWith(' ')) {
        final parts = trimmed.split(':');
        if (parts.isNotEmpty) {
          currentTarget = parts[0].trim();
          targets[currentTarget] = [];

          // Check for inline commands (e.g., "build: echo 'Building'")
          if (parts.length > 1 && parts[1].trim().isNotEmpty) {
            targets[currentTarget]!.add(parts[1].trim());
          }
        }
      }
      // Parse recipe lines (indented with tab or spaces)
      else if ((line.startsWith('\t') || line.startsWith('  ')) &&
          currentTarget != null) {
        final command = line.replaceFirst(RegExp(r'^\s+'), '').trim();
        if (command.isNotEmpty && !command.startsWith('#')) {
          targets[currentTarget]!.add(command);
        }
      }
    }

    // Convert targets to FlowCmd structure
    if (targets.isEmpty) {
      errors.add('No targets found in Makefile');
      return ParseResult(groups: [], errors: errors);
    }

    // Create items from targets
    final List<ItemModel> items = [];

    for (final entry in targets.entries) {
      final targetName = entry.key;
      final commands = entry.value;

      if (commands.isNotEmpty) {
        final actions = commands
            .asMap()
            .entries
            .map((e) => ActionModel(value: e.value, type: ActionType.sh))
            .toList();

        items.add(
          ItemModel(
            name: targetName,
            actions: actions,
            color: _getColorEnumForTarget(targetName),
            notification: const NotificationModel(
              isEnabled: false,
              alert: false,
              sound: false,
            ),
            description: targetDocs[targetName],
          ),
        );
      }
    }

    if (items.isEmpty) {
      errors.add('No executable targets found');
      return ParseResult(groups: [], errors: errors);
    }

    // Create a group containing all targets
    final group = HomeGroup(
      name: 'Makefile Targets',
      description: 'Imported from Makefile',
      items: items,
    );

    groups.add(group);
    return ParseResult(groups: groups, errors: errors);
  }

  /// Assign colors to targets based on common naming patterns
  static AppColorsEnum _getColorEnumForTarget(String targetName) {
    final lower = targetName.toLowerCase();

    if (lower.contains('build') || lower.contains('compile'))
      return AppColorsEnum.blue;
    if (lower.contains('test') || lower.contains('check'))
      return AppColorsEnum.green;
    if (lower.contains('clean') || lower.contains('reset'))
      return AppColorsEnum.red;
    if (lower.contains('deploy') || lower.contains('release'))
      return AppColorsEnum.purple;
    if (lower.contains('install') || lower.contains('setup'))
      return AppColorsEnum.orange;
    if (lower.contains('dev') || lower.contains('debug'))
      return AppColorsEnum.cyan;
    if (lower.contains('run') || lower.contains('start'))
      return AppColorsEnum.teal;
    if (lower.contains('watch') || lower.contains('monitor'))
      return AppColorsEnum.indigo;
    if (lower.contains('format') || lower.contains('lint'))
      return AppColorsEnum.lime;
    if (lower.contains('help') || lower.contains('info'))
      return AppColorsEnum.amber;

    return AppColorsEnum.blue; // Default color
  }

  /// Validate that a string looks like Makefile content
  static bool looksLikeMakefile(String content) {
    // Look for common Makefile patterns
    final hasTargets = RegExp(
      r'^[a-zA-Z_][a-zA-Z0-9_\-]*\s*:',
      multiLine: true,
    ).hasMatch(content);
    final hasRecipes = RegExp(r'^\t[^\t]', multiLine: true).hasMatch(content);
    final hasVariables = content.contains('\$(') || content.contains('\${');

    return hasTargets || hasRecipes || (hasVariables && content.contains(':'));
  }
}

/// Result container for Makefile parsing
class ParseResult {
  final List<HomeGroup> groups;
  final List<String> errors;

  ParseResult({required this.groups, required this.errors});

  bool get isSuccess => errors.isEmpty && groups.isNotEmpty;
  String get errorMessage => errors.join('\n');
}
