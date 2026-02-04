import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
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
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Settings',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () =>
                ref.read(settingsProvider.notifier).refreshAvailability(),
            tooltip: 'Refresh agent availability',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Background Gradient
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colorScheme.surface,
                    colorScheme.primary.withValues(alpha: 0.05),
                    colorScheme.surface,
                  ],
                ),
              ),
            ),
          ),
          // Glass Content
          SafeArea(
            child: settings.isLoading
                ? _buildSkeletonLoader()
                : ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _buildSectionHeader(context, 'KNOWN AGENTS'),
                      const SizedBox(height: 12),
                      ...settings.knownAgents.asMap().entries.map(
                        (entry) =>
                            _buildAgentTile(
                                  context,
                                  entry.value,
                                  onToggle: (enabled) => ref
                                      .read(settingsProvider.notifier)
                                      .toggleAgent(entry.value.id, enabled),
                                )
                                .animate()
                                .fadeIn(
                                  delay: (100 * entry.key).ms,
                                  duration: 400.ms,
                                )
                                .moveX(
                                  begin: -20,
                                  end: 0,
                                  curve: Curves.easeOut,
                                ),
                      ),

                      const SizedBox(height: 32),

                      _buildSectionHeader(context, 'CUSTOM AGENTS'),
                      const SizedBox(height: 12),
                      if (settings.customAgents.isEmpty)
                        _buildEmptyState(context, colorScheme)
                      else
                        ...settings.customAgents.asMap().entries.map(
                          (entry) =>
                              _buildAgentTile(
                                    context,
                                    entry.value,
                                    onToggle: (enabled) => ref
                                        .read(settingsProvider.notifier)
                                        .toggleAgent(entry.value.id, enabled),
                                    onDelete: () => ref
                                        .read(settingsProvider.notifier)
                                        .removeAgent(entry.value.id),
                                  )
                                  .animate()
                                  .fadeIn(
                                    delay: (100 * entry.key).ms,
                                    duration: 400.ms,
                                  )
                                  .moveX(
                                    begin: -20,
                                    end: 0,
                                    curve: Curves.easeOut,
                                  ),
                        ),

                      const SizedBox(height: 16),

                      _buildAddAgentButton(context),

                      const SizedBox(height: 48),

                      _buildSectionHeader(context, 'APPEARANCE'),
                      const SizedBox(height: 24),
                      _buildColorPicker(context, ref),

                      const SizedBox(height: 32),

                      _buildThemeModeToggle(context, ref),
                      const SizedBox(height: 40),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonLoader() {
    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Container(
          height: 72,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainer.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(16),
          ),
        ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms);
      },
    );
  }

  Widget _buildEmptyState(BuildContext context, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.1),
        ),
      ),
      child: Center(
        child: Text(
          'No custom agents added yet.',
          style: GoogleFonts.inter(
            color: colorScheme.onSurface.withValues(alpha: 0.4),
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: GoogleFonts.outfit(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.6),
          letterSpacing: 2.0,
        ),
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.15),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: agent.isEnabled
                    ? colorScheme.primary.withValues(alpha: 0.1)
                    : colorScheme.surfaceContainerHigh.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _getIconData(agent.iconName),
                size: 20,
                color: agent.isEnabled
                    ? colorScheme.primary
                    : colorScheme.onSurface.withValues(alpha: 0.3),
              ),
            ),
            title: Text(
              agent.name,
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            subtitle: Text(
              agent.command,
              style: GoogleFonts.firaCode(
                fontSize: 11,
                color: colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onDelete != null)
                  IconButton(
                    icon: Icon(
                      Icons.delete_sweep_rounded,
                      size: 20,
                      color: colorScheme.error.withValues(alpha: 0.7),
                    ),
                    onPressed: onDelete,
                    tooltip: 'Remove',
                  ),
                Switch(
                  value: agent.isEnabled,
                  onChanged: onToggle,
                  activeThumbColor: colorScheme.primary,
                  activeTrackColor: colorScheme.primary.withValues(alpha: 0.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _getIconData(String? iconName) {
    switch (iconName) {
      case 'smart_toy':
        return Icons.smart_toy_rounded;
      case 'psychology':
        return Icons.psychology_rounded;
      case 'auto_awesome':
        return Icons.auto_awesome_rounded;
      default:
        return Icons.terminal_rounded;
    }
  }

  Widget _buildAddAgentButton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: () => _showAddAgentDialog(context),
      icon: const Icon(Icons.add_rounded, size: 20),
      label: Text(
        'Add Custom Agent',
        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.3)),
      ),
    );
  }

  void _showAddAgentDialog(BuildContext context) {
    final nameController = TextEditingController();
    final commandController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: Theme.of(
            context,
          ).colorScheme.surface.withValues(alpha: 0.9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Add Custom Agent',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Agent Name',
                  hintText: 'e.g., My Agent',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: commandController,
                decoration: InputDecoration(
                  labelText: 'Command',
                  hintText: 'e.g., npx my-agent',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                style: GoogleFonts.firaCode(),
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
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorPicker(BuildContext context, WidgetRef ref) {
    final selectedIndex = ref.watch(settingsProvider).selectedColorIndex;
    final colorScheme = Theme.of(context).colorScheme;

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

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.palette_rounded,
                size: 18,
                color: colorScheme.primary.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 8),
              Text(
                'Brand Color',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: colorScheme.onSurface.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: List.generate(colors.length, (index) {
              final isSelected = index == selectedIndex;
              return GestureDetector(
                onTap: () =>
                    ref.read(settingsProvider.notifier).setColorIndex(index),
                child: AnimatedContainer(
                  duration: 300.ms,
                  curve: Curves.easeOutBack,
                  width: isSelected ? 44 : 36,
                  height: isSelected ? 44 : 36,
                  decoration: BoxDecoration(
                    color: colors[index],
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.2),
                      width: isSelected ? 3 : 1,
                    ),
                    boxShadow: [
                      if (isSelected)
                        BoxShadow(
                          color: colors[index].withValues(alpha: 0.5),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                    ],
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, color: Colors.white, size: 20)
                      : null,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeModeToggle(BuildContext context, WidgetRef ref) {
    final currentMode = ref.watch(settingsProvider).themeMode;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.1),
        ),
      ),
      child: SegmentedButton<ThemeMode>(
        segments: const [
          ButtonSegment(
            value: ThemeMode.light,
            icon: Icon(Icons.light_mode_rounded),
            label: Text('Light'),
          ),
          ButtonSegment(
            value: ThemeMode.system,
            icon: Icon(Icons.brightness_auto_rounded),
            label: Text('Auto'),
          ),
          ButtonSegment(
            value: ThemeMode.dark,
            icon: Icon(Icons.dark_mode_rounded),
            label: Text('Dark'),
          ),
        ],
        selected: {currentMode},
        onSelectionChanged: (Set<ThemeMode> selection) {
          ref.read(settingsProvider.notifier).setThemeMode(selection.first);
        },
        style: SegmentedButton.styleFrom(
          backgroundColor: Colors.transparent,
          selectedBackgroundColor: colorScheme.primaryContainer.withValues(
            alpha: 0.5,
          ),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
