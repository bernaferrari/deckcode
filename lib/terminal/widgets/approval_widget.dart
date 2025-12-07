import 'dart:convert';
import 'package:dev_cleaner/terminal/models/approval_entry.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ApprovalWidget extends StatelessWidget {
  final ApprovalEntry entry;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const ApprovalWidget({
    Key? key,
    required this.entry,
    required this.onApprove,
    required this.onReject,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // If already decided, show static status
    if (entry.isApproved != null) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: entry.isApproved!
              ? Colors.green.withValues(alpha: 0.1)
              : Colors.red.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: entry.isApproved! ? Colors.green : Colors.red,
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            Icon(
              entry.isApproved! ? Icons.check_circle : Icons.cancel,
              size: 20,
              color: entry.isApproved! ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 8),
            Text(
              entry.isApproved!
                  ? "Allowed: ${entry.toolName}"
                  : "Rejected: ${entry.toolName}",
              style: GoogleFonts.ibmPlexMono(
                fontWeight: FontWeight.bold,
                color: entry.isApproved! ? Colors.green : Colors.red,
              ),
            ),
          ],
        ),
      );
    }

    // Pending Approval
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.primary, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange),
              const SizedBox(width: 8),
              Text(
                "Approval Required",
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            "The agent wants to execute this tool:",
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.toolName,
                  style: GoogleFonts.ibmPlexMono(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _prettyPrintJson(entry.args),
                  style: GoogleFonts.ibmPlexMono(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onReject,
                style: TextButton.styleFrom(foregroundColor: colorScheme.error),
                child: const Text("Refuse"),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: onApprove,
                icon: const Icon(Icons.check, size: 18),
                label: const Text("Allow"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _prettyPrintJson(Map<String, dynamic> json) {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(json);
  }
}
