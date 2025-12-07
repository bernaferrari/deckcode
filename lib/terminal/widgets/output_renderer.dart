import 'package:dev_cleaner/terminal/models/approval_entry.dart';
import 'package:dev_cleaner/terminal/widgets/approval_widget.dart';
import 'package:dev_cleaner/terminal/bloc/terminal_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dev_cleaner/terminal/models/terminal_entry.dart';
import 'package:dev_cleaner/terminal/models/trace_entry.dart';
import 'package:dev_cleaner/terminal/widgets/trace_widget.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';

class OutputRenderer extends StatelessWidget {
  final TerminalEntry entry;

  const OutputRenderer({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    if (entry is InputEntry) {
      return _buildInputEntry(context, entry as InputEntry);
    } else if (entry is TextOutputEntry) {
      return _buildTextOutput(context, entry as TextOutputEntry);
    } else if (entry is ErrorEntry) {
      return _buildErrorEntry(context, entry as ErrorEntry);
    } else if (entry is WidgetEntry) {
      return _buildWidgetEntry(context, entry as WidgetEntry);
    } else if (entry is TraceEntry) {
      return TraceWidget(entry: entry as TraceEntry);
    } else if (entry is ApprovalEntry) {
      final approvalEntry = entry as ApprovalEntry;
      return BlocBuilder<TerminalBloc, TerminalState>(
        builder: (context, state) {
          return ApprovalWidget(
            entry: approvalEntry,
            onApprove: () {
              context.read<TerminalBloc>().add(
                ToolApproved(approvalEntry.toolCallId),
              );
            },
            onReject: () {
              context.read<TerminalBloc>().add(
                ToolRejected(approvalEntry.toolCallId),
              );
            },
          );
        },
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildInputEntry(BuildContext context, InputEntry entry) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.chevron_right, color: colorScheme.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              entry.command,
              style: GoogleFonts.ibmPlexMono(
                color: colorScheme.primary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextOutput(BuildContext context, TextOutputEntry entry) {
    // final colorScheme = Theme.of(context).colorScheme;
    if (entry.isMarkdown) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16.0, left: 28.0),
        child: MarkdownBody(
          data: entry.text,
          selectable: true,
          styleSheet: MarkdownStyleSheet(
            code: GoogleFonts.ibmPlexMono(
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest,
              fontSize: 13,
            ),
            codeblockDecoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            blockquoteDecoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
              border: Border(
                left: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 4,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0, left: 28.0),
      child: SelectableText(
        entry.text,
        style: GoogleFonts.ibmPlexMono(fontSize: 14),
      ),
    );
  }

  Widget _buildErrorEntry(BuildContext context, ErrorEntry entry) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0, left: 28.0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.errorContainer.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          entry.error,
          style: GoogleFonts.ibmPlexMono(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      ),
    );
  }

  Widget _buildWidgetEntry(BuildContext context, WidgetEntry entry) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0, left: 28.0, top: 8.0),
      child: entry.widget,
    );
  }
}
