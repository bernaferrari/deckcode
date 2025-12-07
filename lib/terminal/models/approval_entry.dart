import 'package:dev_cleaner/terminal/models/terminal_entry.dart';

class ApprovalEntry extends TerminalEntry {
  final String toolName;
  final Map<String, dynamic> args;
  final String toolCallId;
  final String traceId; // To link back to the trace
  final bool? isApproved; // null = pending, true = approved, false = rejected

  const ApprovalEntry({
    required this.toolName,
    required this.args,
    required this.toolCallId,
    required this.traceId,
    this.isApproved,
  });

  ApprovalEntry copyWith({bool? isApproved}) {
    return ApprovalEntry(
      toolName: this.toolName,
      args: this.args,
      toolCallId: this.toolCallId,
      traceId: this.traceId,
      isApproved: isApproved ?? this.isApproved,
    );
  }
}
