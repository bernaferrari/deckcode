import 'package:acp_client/acp_client.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/app/settings_provider.dart';
import 'package:deckcode/theme/app_type.dart';

/// Lists every agent in the ACP Registry and adds one with a click.
class RegistryBrowser extends ConsumerStatefulWidget {
  const RegistryBrowser({super.key});

  static Future<void> show(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => const RegistryBrowser(),
  );

  @override
  ConsumerState<RegistryBrowser> createState() => _RegistryBrowserState();
}

class _RegistryBrowserState extends ConsumerState<RegistryBrowser> {
  late Future<List<AcpRegistryAgent>> _agents = AcpRegistryAgent.fetch();
  final _search = TextEditingController();
  final _busy = <String, String>{};
  final _errors = <String, String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add(AcpRegistryAgent agent) async {
    setState(() {
      _busy[agent.id] = 'Adding';
      _errors.remove(agent.id);
    });
    try {
      await ref
          .read(settingsProvider.notifier)
          .addFromRegistry(
            agent,
            onStatus: (s) {
              if (mounted) setState(() => _busy[agent.id] = s);
            },
          );
    } catch (e) {
      if (mounted) setState(() => _errors[agent.id] = '$e');
    } finally {
      if (mounted) setState(() => _busy.remove(agent.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final added = {
      for (final a in ref.watch(settingsProvider).agents)
        if (a.registryId != null && a.isEnabled) a.registryId!,
    };

    return Dialog(
      backgroundColor: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CardVisuals.dialogRadius),
        side: BorderSide(color: CardVisuals.panelEdge),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 640),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 4),
              child: Text(
                'ACP Registry',
                style: AppType.serif(
                  size: 20,
                  weight: FontWeight.w500,
                  color: scheme.onSurface,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Agents that speak the Agent Client Protocol. Added agents '
                'show up in the agent picker on the table.',
                style: AppType.sans(
                  size: 12.5,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
              child: TextField(
                controller: _search,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: AppType.sans(size: 13, color: scheme.onSurface),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search agents',
                  prefixIcon: const DeckIcon(DeckGlyph.search, size: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder<List<AcpRegistryAgent>>(
                future: _agents,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 1.6),
                      ),
                    );
                  }
                  if (snap.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Could not reach the registry.',
                            style: AppType.sans(
                              size: 13,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => setState(
                              () => _agents = AcpRegistryAgent.fetch(),
                            ),
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    );
                  }
                  final query = _search.text.trim().toLowerCase();
                  final agents = snap.data!
                      .where((a) => a.isSupportedHere)
                      .where(
                        (a) =>
                            query.isEmpty ||
                            a.name.toLowerCase().contains(query) ||
                            a.description.toLowerCase().contains(query),
                      )
                      .toList();
                  if (agents.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            query.isEmpty
                                ? 'No compatible agents found.'
                                : 'No matching agents.',
                            style: AppType.sans(
                              size: 14,
                              color: scheme.onSurface,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              if (query.isEmpty) {
                                Navigator.pop(context);
                              } else {
                                setState(_search.clear);
                              }
                            },
                            child: Text(
                              query.isEmpty ? 'Back to agents' : 'Clear search',
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                    itemCount: agents.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 12,
                      endIndent: 12,
                      color: scheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                    itemBuilder: (context, i) => _RegistryRow(
                      agent: agents[i],
                      isAdded: added.contains(agents[i].id),
                      busy: _busy[agents[i].id],
                      error: _errors[agents[i].id],
                      onAdd: () => _add(agents[i]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegistryRow extends StatelessWidget {
  final AcpRegistryAgent agent;
  final bool isAdded;
  final String? busy;
  final String? error;
  final VoidCallback onAdd;

  const _RegistryRow({
    required this.agent,
    required this.isAdded,
    required this.busy,
    required this.error,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.55);

    final Widget action;
    if (busy != null) {
      action = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.4),
          ),
          const SizedBox(width: 8),
          Text(busy!, style: AppType.sans(size: 12, color: muted)),
        ],
      );
    } else if (isAdded) {
      action = Text('Added', style: AppType.sans(size: 12, color: muted));
    } else {
      action = OutlinedButton(
        onPressed: onAdd,
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
        child: Text(agent.needsDownload ? 'Download' : 'Add'),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: agent.name,
                        style: AppType.sans(
                          size: 14,
                          weight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      TextSpan(
                        text: '  ${agent.version}',
                        style: AppType.mono(size: 11, color: muted),
                      ),
                    ],
                  ),
                ),
                if (agent.description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    agent.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.sans(size: 12.5, color: muted),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    error!,
                    style: AppType.sans(size: 12, color: scheme.error),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          action,
        ],
      ),
    );
  }
}
