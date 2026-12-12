import '../terminal/terminal_provider.dart';
import '../terminal/session_workspace.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

class ShellEntry {
  final int id;
  final String command;
  final String output;
  final int? exitCode;
  final DateTime startedAt;
  final Duration? elapsed;

  const ShellEntry({
    required this.id,
    required this.command,
    required this.startedAt,
    this.output = '',
    this.exitCode,
    this.elapsed,
  });

  bool get isRunning => exitCode == null;
  bool get failed => exitCode != null && exitCode != 0;

  ShellEntry copyWith({String? output, int? exitCode, Duration? elapsed}) {
    return ShellEntry(
      id: id,
      command: command,
      startedAt: startedAt,
      output: output ?? this.output,
      exitCode: exitCode ?? this.exitCode,
      elapsed: elapsed ?? this.elapsed,
    );
  }
}

class ShellState {
  final List<ShellEntry> entries;
  final String cwd;
  final bool isOpen;

  const ShellState({
    required this.cwd,
    this.entries = const [],
    this.isOpen = false,
  });

  bool get isRunning => entries.isNotEmpty && entries.last.isRunning;

  ShellState copyWith({List<ShellEntry>? entries, String? cwd, bool? isOpen}) {
    return ShellState(
      entries: entries ?? this.entries,
      cwd: cwd ?? this.cwd,
      isOpen: isOpen ?? this.isOpen,
    );
  }
}

/// A plain shell attached to the card table. Commands run one at a time in a
/// login shell, in the session's working directory.
class ShellNotifier extends Notifier<ShellState> {
  static const _maxOutputChars = 60000;
  static final _ansi = RegExp(r'\x1B(?:\[[0-?]*[ -/]*[@-~]|\][^\x07]*\x07)');

  Process? _process;
  int _nextId = 0;

  final SessionWorkspace workspace;

  ShellNotifier(this.workspace);

  @override
  ShellState build() {
    workspace.retainWhileOpen(ref);
    listenSelf((old, next) {
      if (old != null && old.entries.isEmpty != next.entries.isEmpty) {
        ref
            .read(terminalProvider.notifier)
            .setWorkspaceActivity(
              workspace.id,
              hasShellWork: next.entries.isNotEmpty,
            );
      }
    });
    ref.onDispose(() => _process?.kill());
    return ShellState(cwd: workspace.directory ?? Directory.current.path);
  }

  void toggle() => state = state.copyWith(isOpen: !state.isOpen);
  void open() => state = state.copyWith(isOpen: true);
  void close() => state = state.copyWith(isOpen: false);

  void clear() {
    if (state.isRunning) return;
    state = state.copyWith(entries: const []);
  }

  void stop() => _process?.kill(ProcessSignal.sigint);

  /// Runs [command] and resolves with the finished entry.
  Future<ShellEntry?> run(String command) async {
    final trimmed = command.trim();
    if (trimmed.isEmpty || state.isRunning) return null;
    if (trimmed == 'clear') {
      clear();
      return null;
    }

    final entry = ShellEntry(
      id: _nextId++,
      command: trimmed,
      startedAt: DateTime.now(),
    );
    state = state.copyWith(entries: [...state.entries, entry], isOpen: true);

    final stopwatch = Stopwatch()..start();
    Directory? bridge;
    try {
      final shell = Platform.environment['SHELL'] ?? '/bin/zsh';
      var script = trimmed;
      if (!Platform.isWindows && RegExp(r'^cd(?:\s|$)').hasMatch(trimmed)) {
        bridge = await Directory.systemTemp.createTemp('deckcode-cwd-');
        // Keep the working directory separate from command output and preserve
        // the command's exit status, even if a later command in the chain fails.
        final report = shell.endsWith('/fish')
            ? r'set -l deckcode_status $status; pwd -P > "$DECKCODE_CWD_FILE"; exit $deckcode_status'
            : r'deckcode_status=$?; pwd -P > "$DECKCODE_CWD_FILE"; exit "$deckcode_status"';
        script = '$trimmed\n$report';
      }
      final process = await Process.start(
        Platform.isWindows ? 'cmd' : shell,
        Platform.isWindows ? ['/c', trimmed] : ['-lc', script],
        workingDirectory: state.cwd,
        environment: {
          if (bridge != null) 'DECKCODE_CWD_FILE': '${bridge.path}/cwd',
          'TERM': 'dumb',
          'CLICOLOR': '0',
          'NO_COLOR': '1',
        },
      );
      if (!ref.mounted) {
        process.kill();
        return null;
      }
      _process = process;

      final done = Completer<void>();
      var open = 2;
      void onChunk(String chunk) => _append(entry.id, chunk);
      void onDone() {
        if (--open == 0) done.complete();
      }

      process.stdout
          .transform(const Utf8Decoder(allowMalformed: true))
          .listen(onChunk, onDone: onDone);
      process.stderr
          .transform(const Utf8Decoder(allowMalformed: true))
          .listen(onChunk, onDone: onDone);

      final code = await process.exitCode;
      await done.future.timeout(const Duration(seconds: 2), onTimeout: () {});
      if (bridge != null && ref.mounted) {
        final report = File('${bridge.path}/cwd');
        if (await report.exists()) {
          final path = (await report.readAsString()).replaceFirst(
            RegExp(r'\n$'),
            '',
          );
          if (ref.mounted && path.isNotEmpty) state = state.copyWith(cwd: path);
        }
      }
      _process = null;
      stopwatch.stop();
      return _finish(entry.id, code, elapsed: stopwatch.elapsed);
    } catch (e) {
      _process = null;
      _append(entry.id, '$e\n');
      return _finish(entry.id, 127, elapsed: stopwatch.elapsed);
    } finally {
      if (bridge != null) await bridge.delete(recursive: true);
    }
  }

  void _append(int id, String chunk) {
    if (!ref.mounted) return;
    final clean = chunk.replaceAll(_ansi, '').replaceAll('\r\n', '\n');
    _update(id, (e) {
      var output = e.output + clean;
      if (output.length > _maxOutputChars) {
        output = output.substring(output.length - _maxOutputChars);
      }
      return e.copyWith(output: output);
    });
  }

  ShellEntry? _finish(int id, int code, {Duration? elapsed}) {
    if (!ref.mounted) return null;
    _update(
      id,
      (e) => e.copyWith(exitCode: code, elapsed: elapsed ?? Duration.zero),
    );
    return state.entries.where((e) => e.id == id).firstOrNull;
  }

  void _update(int id, ShellEntry Function(ShellEntry) fn) {
    state = state.copyWith(
      entries: [
        for (final e in state.entries)
          if (e.id == id) fn(e) else e,
      ],
    );
  }
}

final sessionShellProvider = NotifierProvider.autoDispose
    .family<ShellNotifier, ShellState, SessionWorkspace>(ShellNotifier.new);

final shellProvider = Provider(
  (ref) => ref.watch(sessionShellProvider(ref.watch(activeWorkspaceProvider))),
);
final shellControllerProvider = Provider(
  (ref) => ref.watch(
    sessionShellProvider(ref.watch(activeWorkspaceProvider)).notifier,
  ),
);

/// Formats a finished command as prompt context for an agent.
String shellEntryAsContext(ShellEntry entry, {int maxChars = 6000}) {
  var output = entry.output.trimRight();
  if (output.length > maxChars) {
    output = '…\n${output.substring(output.length - maxChars)}';
  }
  final longest = RegExp(r'`+')
      .allMatches('${entry.command}\n$output')
      .fold(2, (n, match) => match[0]!.length > n ? match[0]!.length : n);
  final fence = '`' * (longest + 1);
  return 'Terminal output (exit ${entry.exitCode ?? '?'}):\n'
      '$fence\n\$ ${entry.command}\n$output\n$fence';
}
