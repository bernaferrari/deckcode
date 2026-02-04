import 'dart:ui';
import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:simple_cmd/app/router/app_router.dart';
import 'package:simple_cmd/app/layout_provider.dart';
import 'package:simple_cmd/app/settings_provider.dart';
import 'package:simple_cmd/profiles/profile_provider.dart';

import 'package:simple_cmd/app/keyboard_shortcuts_dialog.dart';

@RoutePage(name: 'HomeRoute')
class HomePanel extends ConsumerWidget {
  final Color containerColor;
  const HomePanel({super.key, required this.containerColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isExtended = !ref.watch(layoutProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final enabledAgents = ref.watch(settingsProvider).enabledAgents;
    final sessions = ref.watch(terminalProvider).sessions;
    final activeSessionId = ref.watch(terminalProvider).activeSessionId;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.fastOutSlowIn,
      width: isExtended ? 300 : 80,
      // No decoration here, we do it inside for glass
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              color: colorScheme.surface.withValues(alpha: 0.6), // Glassy
              border: Border(
                right: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.1),
                ),
              ),
            ),
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: isExtended ? 300 : 80,
              maxWidth: isExtended ? 300 : 80,
              child: SizedBox(
                width: isExtended ? 300 : 80,
                child: SafeArea(
                  child: Column(
                    children: [
                      _buildHeader(context, ref, isExtended, colorScheme),
                      const SizedBox(height: 16),
                      _buildNewSessionButton(
                        context,
                        ref,
                        isExtended,
                        colorScheme,
                        enabledAgents,
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _buildSessionsList(
                          context,
                          ref,
                          isExtended,
                          sessions,
                          activeSessionId,
                          colorScheme,
                        ),
                      ),

                      _buildProfileSection(
                        context,
                        ref,
                        isExtended,
                        colorScheme,
                      ),
                      _buildUsageButton(context, ref, isExtended, colorScheme),
                      _buildFooter(context, ref, isExtended, colorScheme),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    WidgetRef ref,
    bool isExtended,
    ColorScheme colorScheme,
  ) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isExtended ? 24 : 0,
        16,
        isExtended ? 24 : 0,
        0,
      ),
      child: Row(
        mainAxisAlignment: isExtended
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.center,
        children: [
          if (isExtended)
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 24,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Text(
                  'Simple CMD',
                  style: GoogleFonts.outfit(
                    // Using Outfit/Inter for modern look
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            )
          else
            IconButton(
              icon: Icon(
                Icons.menu_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
              onPressed: () =>
                  ref.read(layoutProvider.notifier).toggleSidebar(),
              tooltip: 'Expand',
            ),

          if (isExtended)
            IconButton(
              icon: Icon(
                Icons.menu_open_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
              onPressed: () =>
                  ref.read(layoutProvider.notifier).toggleSidebar(),
              tooltip: 'Collapse',
            ),
        ],
      ),
    );
  }

  Widget _buildNewSessionButton(
    BuildContext context,
    WidgetRef ref,
    bool isExtended,
    ColorScheme colorScheme,
    List<dynamic> agents,
  ) {
    // M3 Extended FAB style for Drawer
    if (isExtended) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          height: 56, // Standard M3 FAB height
          child: Material(
            color: colorScheme.primaryContainer, // standard FAB container
            borderRadius: BorderRadius.circular(16), // M3 medium radius
            elevation: 0,
            child: InkWell(
              onTap: () => _handleNewSession(ref, agents),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_square,
                      size: 24,
                      color: colorScheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 16),
                    Text(
                      'New Chat',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } else {
      // Compact: Small FAB
      return SizedBox(
        width: 48,
        height: 48,
        child: Material(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
          elevation: 2, // Slight elevation for compactness to pop
          child: InkWell(
            onTap: () => _handleNewSession(ref, agents),
            borderRadius: BorderRadius.circular(12),
            child: Center(
              child: Icon(
                Icons.edit_square,
                size: 24,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ),
      );
    }
  }

  void _handleNewSession(WidgetRef ref, List<dynamic> agents) {
    // Create a new empty session.
    // The OutputRenderer will detect empty history and show WelcomeScreen,
    // allowing the user to select an agent.
    ref
        .read(terminalProvider.notifier)
        .createSession(
          'New Chat',
          command: null, // No command = no connection = empty history
        );
  }

  Widget _buildSessionsList(
    BuildContext context,
    WidgetRef ref,
    bool isExtended,
    List<dynamic> sessions,
    String activeSessionId,
    ColorScheme colorScheme,
  ) {
    if (sessions.isEmpty || !isExtended) return const SizedBox.shrink();

    // 1. Sort by lastActive desc
    final sorted = List<dynamic>.from(sessions)
      ..sort((a, b) => b.lastActive.compareTo(a.lastActive));

    // 2. Limit to 5
    final limit = 5;
    final recent = sorted.take(limit).toList();
    final hasMore = sessions.length > limit;

    // 3. Group
    final grouped = <String, List<dynamic>>{};
    final now = DateTime.now();

    for (final s in recent) {
      final diff = now.difference(s.lastActive);
      String key;
      if (diff.inMinutes < 60) {
        key = 'Just now';
      } else if (diff.inHours < 24 && s.lastActive.day == now.day) {
        key = 'Today';
      } else if (diff.inHours < 48 && s.lastActive.day == now.day - 1) {
        key = 'Yesterday';
      } else {
        key = 'Older';
      }
      grouped.putIfAbsent(key, () => []).add(s);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ...grouped.entries.map((entry) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isExtended)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Text(
                          entry.key.toUpperCase(),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ),
                    ...entry.value.map((session) {
                      final isActive = session.id == activeSessionId;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: _buildSessionItem(
                          context,
                          ref,
                          session,
                          isActive: isActive,
                          isExtended: isExtended,
                          colorScheme: colorScheme,
                        ),
                      );
                    }),
                  ],
                );
              }),
              if (hasMore && isExtended)
                Padding(
                  padding: const EdgeInsets.only(top: 12, left: 4, right: 4),
                  child: TextButton(
                    onPressed: () {
                      // Navigate to full history
                      context.router.push(const HistoryRoute());
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: colorScheme.secondary,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'View all history',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: colorScheme.secondary.withValues(alpha: 0.7),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSessionItem(
    BuildContext context,
    WidgetRef ref,
    dynamic session, {
    required bool isActive,
    required bool isExtended,
    required ColorScheme colorScheme,
  }) {
    // M3 Navigation Drawer Item style

    final activeColor = colorScheme.secondaryContainer;
    final activeOnColor = colorScheme.onSecondaryContainer;
    final inactiveOnColor = colorScheme.onSurfaceVariant;

    if (isExtended) {
      return _HoverableItem(
        onTap: () =>
            ref.read(terminalProvider.notifier).switchSession(session.id),
        isActive: isActive,
        colorScheme: colorScheme,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: isActive ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            children: [
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  session.name,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: isActive ? activeOnColor : colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isActive || ref.read(terminalProvider).sessions.length > 1)
                IconButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    ref
                        .read(terminalProvider.notifier)
                        .deleteSession(session.id);
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: isActive
                        ? activeOnColor.withValues(alpha: 0.7)
                        : inactiveOnColor,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
      );
    } else {
      // Compact Rail Item
      return Center(
        child: Tooltip(
          message: session.name,
          child: _HoverableItem(
            onTap: () =>
                ref.read(terminalProvider.notifier).switchSession(session.id),
            isActive: isActive,
            colorScheme: colorScheme,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56,
              height: 32,
              decoration: BoxDecoration(
                color: isActive ? activeColor : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                isActive ? Icons.terminal_rounded : Icons.terminal_outlined,
                size: 18,
                color: isActive ? activeOnColor : colorScheme.onSurface,
              ),
            ),
          ),
        ),
      );
    }
  }

  Widget _buildProfileSection(
    BuildContext context,
    WidgetRef ref,
    bool isExtended,
    ColorScheme colorScheme,
  ) {
    final profileState = ref.watch(profileProvider);
    final activeProfile = profileState.activeProfile;

    if (!isExtended) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: IconButton(
          icon: Icon(
            activeProfile != null
                ? Icons.person_rounded
                : Icons.person_outline_rounded,
            color: activeProfile != null
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          ),
          onPressed: () => _showProfileMenu(context, ref, colorScheme),
          tooltip: activeProfile?.name ?? 'Select Profile',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showProfileMenu(context, ref, colorScheme),
          borderRadius: BorderRadius.circular(28),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(
                  activeProfile != null
                      ? Icons.person_rounded
                      : Icons.person_outline_rounded,
                  size: 24,
                  color: activeProfile != null
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        activeProfile?.name ?? 'No Profile',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      if (activeProfile != null)
                        Text(
                          'Active',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showProfileMenu(
    BuildContext context,
    WidgetRef ref,
    ColorScheme colorScheme,
  ) {
    final profileState = ref.read(profileProvider);

    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                'Agent Profile',
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(
                Icons.person_off_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
              title: Text('No Profile', style: GoogleFonts.inter()),
              selected: profileState.activeProfileId == null,
              selectedTileColor: colorScheme.primaryContainer.withValues(
                alpha: 0.3,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onTap: () {
                ref.read(profileProvider.notifier).setActive(null);
                Navigator.pop(context);
              },
            ),
            const Divider(),
            ...profileState.profiles.map((profile) {
              final isSelected = profile.id == profileState.activeProfileId;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: isSelected
                      ? colorScheme.primaryContainer.withValues(alpha: 0.3)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () {
                      ref.read(profileProvider.notifier).setActive(profile.id);
                      Navigator.pop(context);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? colorScheme.primary.withValues(alpha: 0.15)
                                  : colorScheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _getProfileIcon(profile.iconName),
                              size: 20,
                              color: isSelected
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      profile.name,
                                      style: GoogleFonts.inter(
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                    if (isSelected) ...[
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 16,
                                        color: colorScheme.primary,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: colorScheme.outlineVariant
                                          .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Text(
                                    profile.systemPrompt.length > 80
                                        ? '"${profile.systemPrompt.substring(0, 80)}..."'
                                        : '"${profile.systemPrompt}"',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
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
              );
            }),
          ],
        ),
      ),
    );
  }

  IconData _getProfileIcon(String? iconName) {
    switch (iconName) {
      case 'architecture':
        return Icons.architecture_rounded;
      case 'rate_review':
        return Icons.rate_review_rounded;
      case 'flutter_dash':
        return Icons.flutter_dash_rounded;
      default:
        return Icons.smart_toy_rounded;
    }
  }

  Widget _buildUsageButton(
    BuildContext context,
    WidgetRef ref,
    bool isExtended,
    ColorScheme colorScheme,
  ) {
    if (!isExtended) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: IconButton(
          icon: Icon(
            Icons.bar_chart_rounded,
            color: colorScheme.onSurfaceVariant,
          ),
          onPressed: () {
            ref.read(layoutProvider.notifier).setCompact(false);
            context.router.push(const UsageRoute());
          },
          tooltip: 'Usage',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.router.push(const UsageRoute()),
          borderRadius: BorderRadius.circular(28),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(
                  Icons.bar_chart_rounded,
                  size: 24,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Text(
                  'Usage',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    WidgetRef ref,
    bool isExtended,
    ColorScheme colorScheme,
  ) {
    if (!isExtended) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(
                Icons.keyboard_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
              onPressed: () => KeyboardShortcutsDialog.show(context),
              tooltip: 'Keyboard Shortcuts',
            ),
            const SizedBox(height: 8),
            IconButton(
              icon: Icon(
                Icons.settings_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
              onPressed: () {
                ref.read(layoutProvider.notifier).setCompact(false);
                context.router.push(const SettingsRoute());
              },
              tooltip: 'Settings',
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => KeyboardShortcutsDialog.show(context),
              borderRadius: BorderRadius.circular(28),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(
                      Icons.keyboard_rounded,
                      size: 20,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Shortcuts',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '⌘?',
                      style: GoogleFonts.firaCode(
                        fontSize: 11,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => context.router.push(const SettingsRoute()),
              borderRadius: BorderRadius.circular(28),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(
                      Icons.settings_outlined,
                      size: 20,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Settings',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '⌘,',
                      style: GoogleFonts.firaCode(
                        fontSize: 11,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HoverableItem extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool isActive;
  final ColorScheme colorScheme;

  const _HoverableItem({
    required this.child,
    required this.onTap,
    required this.isActive,
    required this.colorScheme,
  });

  @override
  State<_HoverableItem> createState() => _HoverableItemState();
}

class _HoverableItemState extends State<_HoverableItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _isHovered ? 1.02 : 1.0,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: (_isHovered && !widget.isActive)
                  ? widget.colorScheme.onSurface.withValues(alpha: 0.05)
                  : Colors.transparent,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
