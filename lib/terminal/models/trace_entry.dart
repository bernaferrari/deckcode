import 'package:dev_cleaner/terminal/models/terminal_entry.dart';

class TraceStep {
  final String title;
  final String? detail;
  final bool isCompleted;
  final bool isError;
  final int timestamp; // relative or absolute

  const TraceStep({
    required this.title,
    this.detail,
    this.isCompleted = false,
    this.isError = false,
    this.timestamp = 0,
  });

  TraceStep copyWith({
    String? title,
    String? detail,
    bool? isCompleted,
    bool? isError,
  }) {
    return TraceStep(
      title: title ?? this.title,
      detail: detail ?? this.detail,
      isCompleted: isCompleted ?? this.isCompleted,
      isError: isError ?? this.isError,
      timestamp: this.timestamp,
    );
  }
}

class TraceEntry extends TerminalEntry {
  final List<TraceStep> steps;
  final bool isDone;
  final String id; // Unique ID to help Bloc find and update it

  const TraceEntry({
    required this.id,
    this.steps = const [],
    this.isDone = false,
  });

  TraceEntry copyWith({List<TraceStep>? steps, bool? isDone}) {
    return TraceEntry(
      id: this.id,
      steps: steps ?? this.steps,
      isDone: isDone ?? this.isDone,
    );
  }
}
