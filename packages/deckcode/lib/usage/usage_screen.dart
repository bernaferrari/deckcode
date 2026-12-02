import 'package:auto_route/auto_route.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/usage/usage_provider.dart';

@RoutePage()
class UsageScreen extends ConsumerWidget {
  const UsageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(usageProvider);
    final scheme = Theme.of(context).colorScheme;
    final totalTokens = stats.totalInputTokens + stats.totalOutputTokens;
    // A rough blended rate of $5 per million tokens.
    final cost = totalTokens / 1000000 * 5.0;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        leading: const CloseButton(),
        backgroundColor: scheme.surface,
        title: Text(
          'Usage',
          style: AppType.sans(size: 16, weight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            'Tokens used',
            style: AppType.sans(size: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatCompact(totalTokens),
              style: AppType.sans(
                size: 34,
                weight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${_formatCost(cost)} estimated · updated '
            '${_formatDate(stats.lastUpdated)}',
            style: AppType.sans(size: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              children: [
                _Metric(
                  icon: DeckGlyph.person,
                  label: 'Your messages',
                  value: '${stats.totalUserMessages}',
                ),
                const _Rule(),
                _Metric(
                  icon: DeckGlyph.cpu,
                  label: 'Agent replies',
                  value: '${stats.totalAgentMessages}',
                ),
                const _Rule(),
                _Metric(
                  icon: DeckGlyph.arrowDownLeft,
                  label: 'Input tokens',
                  value: _formatCompact(stats.totalInputTokens),
                ),
                const _Rule(),
                _Metric(
                  icon: DeckGlyph.arrowUpRight,
                  label: 'Output tokens',
                  value: _formatCompact(stats.totalOutputTokens),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => ref.read(usageProvider.notifier).reset(),
              style: TextButton.styleFrom(
                foregroundColor: scheme.onSurfaceVariant,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              child: Text('Reset', style: AppType.sans(size: 12.5)),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatCompact(int number) {
    if (number < 1000) return '$number';
    if (number < 1000000) return '${(number / 1000).toStringAsFixed(1)}K';
    return '${(number / 1000000).toStringAsFixed(2)}M';
  }

  static String _formatCost(double cost) {
    if (cost == 0) return '\$0';
    if (cost < 0.01) return '< \$0.01';
    return '\$${cost.toStringAsFixed(2)}';
  }

  static String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${date.month}/${date.day}/${date.year}';
  }
}

class _Metric extends StatelessWidget {
  final DeckGlyph icon;
  final String label;
  final String value;

  const _Metric({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          DeckIcon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.sans(size: 13, color: scheme.onSurface),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: AppType.mono(
              size: 13,
              weight: FontWeight.w500,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    indent: 40,
    color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.3),
  );
}
