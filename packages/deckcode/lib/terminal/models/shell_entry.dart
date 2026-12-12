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

  Map<String, dynamic> toJson() => {
    'id': id,
    'command': command,
    'output': output,
    'exit': exitCode,
    'started': startedAt.toIso8601String(),
    'elapsed': elapsed?.inMicroseconds,
  };

  static List<ShellEntry> restore(dynamic rows) {
    final result = <ShellEntry>[];
    if (rows is List) {
      for (final row in rows) {
        try {
          result.add(
            ShellEntry(
              id: row['id'],
              command: row['command'],
              output: row['output'],
              exitCode: row['exit'] as int,
              startedAt: DateTime.parse(row['started']),
              elapsed: Duration(microseconds: row['elapsed'] ?? 0),
            ),
          );
        } catch (_) {
          /* Skip incomplete commands. */
        }
      }
    }
    return result;
  }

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
