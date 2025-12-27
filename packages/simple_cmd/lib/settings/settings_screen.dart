import 'package:flutter/material.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/app/settings_provider.dart';
import 'package:codex_acp/codex_acp.dart';

@RoutePage(name: 'SettingsRoute')
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Settings',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed:
                () => ref.read(settingsProvider.notifier).refreshAvailability(),
            tooltip: 'Refresh agent availability',
          ),
        ],
      ),
      body:
          settings.isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Known Agents Section
                  _buildSectionHeader(context, 'KNOWN AGENTS'),
                  const SizedBox(height: 8),
                  ...settings.knownAgents.map(
                    (agent) => _buildAgentTile(
                      context,
                      agent,
                      onToggle:
                          (enabled) => ref
                              .read(settingsProvider.notifier)
                              .toggleAgent(agent.id, enabled),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Custom Agents Section
                  _buildSectionHeader(context, 'CUSTOM AGENTS'),
                  const SizedBox(height: 8),
                  if (settings.customAgents.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No custom agents added yet.',
                        style: GoogleFonts.inter(
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                    )
                  else
                    ...settings.customAgents.map(
                      (agent) => _buildAgentTile(
                        context,
                        agent,
                        onToggle:
                            (enabled) => ref
                                .read(settingsProvider.notifier)
                                .toggleAgent(agent.id, enabled),
                        onDelete:
                            () => ref
                                .read(settingsProvider.notifier)
                                .removeAgent(agent.id),
                      ),
                    ),

                  const SizedBox(height: 16),

                  // Add Custom Agent Button
                  OutlinedButton.icon(
                    onPressed: () => _showAddAgentDialog(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Custom Agent'),
                  ),

                  const SizedBox(height: 32),

                  // Theme Section
                  _buildSectionHeader(context, 'APPEARANCE'),
                  const SizedBox(height: 16),
                  _buildColorPicker(context, ref),

                  const SizedBox(height: 24),

                  _buildThemeModeToggle(context, ref),
                ],
              ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildAgentTile(
    BuildContext context,
    AgentConfig agent, {
    required ValueChanged<bool> onToggle,
    VoidCallback? onDelete,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          _getIconData(agent.iconName),
          color:
              agent.isEnabled
                  ? colorScheme.primary
                  : colorScheme.onSurface.withValues(alpha: 0.4),
        ),
        title: Text(
          agent.name,
          style: GoogleFonts.inter(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          agent.command,
          style: GoogleFonts.ibmPlexMono(
            fontSize: 12,
            color: colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: onDelete,
                tooltip: 'Remove',
              ),
            Switch(value: agent.isEnabled, onChanged: onToggle),
          ],
        ),
      ),
    );
  }

  IconData _getIconData(String? iconName) {
    switch (iconName) {
      case 'smart_toy':
        return Icons.smart_toy;
      case 'psychology':
        return Icons.psychology;
      case 'auto_awesome':
        return Icons.auto_awesome;
      default:
        return Icons.terminal;
    }
  }

  void _showAddAgentDialog(BuildContext context) {
    final nameController = TextEditingController();
    final commandController = TextEditingController();

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              'Add Custom Agent',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Agent Name',
                    hintText: 'e.g., My Agent',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: commandController,
                  decoration: const InputDecoration(
                    labelText: 'Command',
                    hintText: 'e.g., npx my-agent',
                  ),
                  style: GoogleFonts.ibmPlexMono(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (nameController.text.isNotEmpty &&
                      commandController.text.isNotEmpty) {
                    ref
                        .read(settingsProvider.notifier)
                        .addCustomAgent(
                          name: nameController.text,
                          command: commandController.text,
                        );
                    Navigator.of(ctx).pop();
                  }
                },
                child: const Text('Add'),
              ),
            ],
          ),
    );
  }

  Widget _buildColorPicker(BuildContext context, WidgetRef ref) {
    final selectedIndex = ref.watch(settingsProvider).selectedColorIndex;

    final colors = [
      Colors.blue,
      Colors.purple,
      Colors.deepPurple,
      Colors.indigo,
      Colors.teal,
      Colors.green,
      Colors.orange,
      Colors.pink,
      Colors.red,
      Colors.brown,
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: List.generate(colors.length, (index) {
        final isSelected = index == selectedIndex;
        return GestureDetector(
          onTap: () => ref.read(settingsProvider.notifier).setColorIndex(index),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors[index],
              shape: BoxShape.circle,
              border:
                  isSelected
                      ? Border.all(
                        color: Theme.of(context).colorScheme.onSurface,
                        width: 3,
                      )
                      : null,
              boxShadow:
                  isSelected
                      ? [
                        BoxShadow(
                          color: colors[index].withValues(alpha: 0.4),
                          blurRadius: 8,
                          spreadRadius: 2,
                        ),
                      ]
                      : null,
            ),
            child:
                isSelected
                    ? const Icon(Icons.check, color: Colors.white, size: 20)
                    : null,
          ),
        );
      }),
    );
  }

  Widget _buildThemeModeToggle(BuildContext context, WidgetRef ref) {
    final currentMode = ref.watch(settingsProvider).themeMode;

    return SegmentedButton<ThemeMode>(
      segments: const [
        ButtonSegment(
          value: ThemeMode.light,
          icon: Icon(Icons.light_mode),
          label: Text('Light'),
        ),
        ButtonSegment(
          value: ThemeMode.system,
          icon: Icon(Icons.brightness_auto),
          label: Text('Auto'),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          icon: Icon(Icons.dark_mode),
          label: Text('Dark'),
        ),
      ],
      selected: {currentMode},
      onSelectionChanged: (Set<ThemeMode> selection) {
        ref.read(settingsProvider.notifier).setThemeMode(selection.first);
      },
    );
  }
}
