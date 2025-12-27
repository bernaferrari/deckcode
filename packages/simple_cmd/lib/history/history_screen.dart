import 'package:flutter/material.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';

/// Shows real session history from TerminalProvider
@RoutePage(name: 'HistoryRoute')
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(terminalProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'History',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      body:
          state.sessions.isEmpty
              ? Center(
                child: Text(
                  'No sessions yet.',
                  style: GoogleFonts.inter(
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              )
              : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: state.sessions.length,
                itemBuilder: (context, index) {
                  final session = state.sessions[index];
                  final isActive = session.id == state.activeSessionId;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: isActive ? colorScheme.primaryContainer : null,
                    child: ListTile(
                      leading: Icon(
                        session.isConnected
                            ? Icons.cloud_done
                            : Icons.laptop_mac,
                        color:
                            isActive
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                      title: Text(
                        session.name,
                        style: GoogleFonts.inter(
                          fontWeight:
                              isActive ? FontWeight.w600 : FontWeight.w400,
                          color:
                              isActive ? colorScheme.onPrimaryContainer : null,
                        ),
                      ),
                      subtitle: Text(
                        '${session.history.length} commands',
                        style: GoogleFonts.ibmPlexMono(
                          fontSize: 12,
                          color:
                              isActive
                                  ? colorScheme.onPrimaryContainer.withValues(
                                    alpha: 0.7,
                                  )
                                  : colorScheme.onSurface.withValues(
                                    alpha: 0.5,
                                  ),
                        ),
                      ),
                      trailing:
                          isActive
                              ? Chip(
                                label: Text(
                                  'Active',
                                  style: GoogleFonts.inter(fontSize: 11),
                                ),
                                backgroundColor: colorScheme.primary,
                                labelStyle: TextStyle(
                                  color: colorScheme.onPrimary,
                                ),
                              )
                              : IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                ),
                                onPressed: () {
                                  // Could add delete session functionality
                                },
                                tooltip: 'Delete',
                              ),
                      onTap: () {
                        ref
                            .read(terminalProvider.notifier)
                            .switchSession(session.id);
                        context.router.maybePop();
                      },
                    ),
                  );
                },
              ),
    );
  }
}
