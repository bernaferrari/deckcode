import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'terminal_provider.dart';

/// A session moved to another folder starts a fresh table and shell there.
typedef SessionWorkspace = ({String id, String? directory});

final activeWorkspaceProvider = Provider<SessionWorkspace>(
  (ref) => ref.watch(
    terminalProvider.select((state) {
      final session = state.sessions.firstWhere(
        (s) => s.id == state.activeSessionId,
      );
      return (id: session.id, directory: session.workingDirectory);
    }),
  ),
);

extension WorkspaceLifetime on SessionWorkspace {
  bool isOpen(TerminalState terminal) => terminal.sessions.any(
    (s) => s.id == id && s.workingDirectory == directory,
  );

  void retainWhileOpen(Ref ref) {
    final link = ref.keepAlive();
    ref.listen(terminalProvider.select(isOpen), (_, open) {
      if (!open) link.close();
    });
  }
}
