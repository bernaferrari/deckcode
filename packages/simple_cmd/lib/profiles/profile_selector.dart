import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:simple_cmd/profiles/profile_model.dart';
import 'package:simple_cmd/profiles/profile_provider.dart';

/// Dropdown selector for agent profiles
class ProfileSelector extends ConsumerWidget {
  final ValueChanged<AgentProfile?>? onChanged;

  const ProfileSelector({super.key, this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileState = ref.watch(profileProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return PopupMenuButton<String?>(
      initialValue: profileState.activeProfileId,
      onSelected: (id) {
        ref.read(profileProvider.notifier).setActive(id);
        if (onChanged != null) {
          final profile = id != null
              ? profileState.profiles.firstWhere(
                  (p) => p.id == id,
                  orElse: () => profileState.profiles.first,
                )
              : null;
          onChanged!(profile);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String?>(
          value: null,
          child: Row(
            children: [
              Icon(
                Icons.person_outline,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Text(
                'No Profile',
                style: TextStyle(
                  fontFamily: 'PlexSans',
                  fontSize: 14,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        ...profileState.profiles.map(
          (profile) => PopupMenuItem<String>(
            value: profile.id,
            child: Row(
              children: [
                Icon(
                  _getIcon(profile.iconName),
                  size: 20,
                  color: profile.id == profileState.activeProfileId
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        profile.name,
                        style: TextStyle(
                          fontFamily: 'PlexSans',
                          fontSize: 14,
                          fontWeight: profile.id == profileState.activeProfileId
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        profile.systemPrompt.length > 50
                            ? '${profile.systemPrompt.substring(0, 50)}...'
                            : profile.systemPrompt,
                        style: TextStyle(
                          fontFamily: 'PlexSans',
                          fontSize: 11,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              profileState.activeProfile != null
                  ? _getIcon(profileState.activeProfile!.iconName)
                  : Icons.person_outline,
              size: 18,
              color: profileState.activeProfile != null
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Text(
              profileState.activeProfile?.name ?? 'No Profile',
              style: TextStyle(
                fontFamily: 'PlexSans',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIcon(String? iconName) {
    switch (iconName) {
      case 'architecture':
        return Icons.architecture_rounded;
      case 'rate_review':
        return Icons.rate_review_rounded;
      case 'flutter_dash':
        return Icons.flutter_dash_rounded;
      case 'code':
        return Icons.code_rounded;
      case 'security':
        return Icons.security_rounded;
      default:
        return Icons.smart_toy_rounded;
    }
  }
}
