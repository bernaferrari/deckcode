import 'package:flutter/material.dart';

/// Centralized error handling and recovery
class ErrorHandler {
  /// Handle and display errors to user
  static void showError(
    BuildContext context, {
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 5),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white70,
                  ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade600,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        action: actionLabel != null && onAction != null
            ? SnackBarAction(
                label: actionLabel,
                onPressed: onAction,
                textColor: Colors.white,
              )
            : null,
      ),
    );
  }

  /// Show a warning message
  static void showWarning(
    BuildContext context, {
    required String title,
    required String message,
    Duration duration = const Duration(seconds: 4),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white70,
                  ),
            ),
          ],
        ),
        backgroundColor: Colors.orange.shade600,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  /// Show a success message
  static void showSuccess(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white,
              ),
        ),
        backgroundColor: Colors.green.shade600,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  /// Show an info message
  static void showInfo(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white,
              ),
        ),
        backgroundColor: Colors.blue.shade600,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  /// Handle file picker errors
  static String getFilePickerErrorMessage(String? error) {
    if (error == null || error.isEmpty) {
      return 'No file selected';
    }

    if (error.contains('permission')) {
      return 'Permission denied. Please allow file access.';
    }

    if (error.contains('format')) {
      return 'Invalid file format. Please check the file.';
    }

    return 'Error opening file: $error';
  }

  /// Handle process execution errors
  static String getProcessErrorMessage(String? error, {String? processName}) {
    final prefix = processName != null ? '$processName: ' : '';

    if (error == null || error.isEmpty) {
      return '${prefix}Process failed to execute';
    }

    if (error.contains('timeout')) {
      return '${prefix}Process timed out. The operation took too long.';
    }

    if (error.contains('permission')) {
      return '${prefix}Permission denied. Check file permissions.';
    }

    if (error.contains('not found')) {
      return '${prefix}Command or file not found.';
    }

    return '${prefix}Error: $error';
  }

  /// Handle import errors
  static String getImportErrorMessage(String? error) {
    if (error == null || error.isEmpty) {
      return 'Import failed. Please try again.';
    }

    if (error.contains('parse')) {
      return 'Unable to parse file. Check the file format.';
    }

    if (error.contains('empty')) {
      return 'File is empty or contains no importable items.';
    }

    if (error.contains('duplicate')) {
      return 'Some items already exist. Check for duplicates.';
    }

    return 'Import error: $error';
  }

  /// Show an error dialog
  static Future<void> showErrorDialog(
    BuildContext context, {
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) async {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                onAction();
              },
              child: Text(actionLabel),
            ),
        ],
      ),
    );
  }

  /// Show a confirmation dialog
  static Future<bool> showConfirmDialog(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Yes',
    String cancelLabel = 'No',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancelLabel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    return result ?? false;
  }
}

/// Exception types for better error handling
class FlowCmdException implements Exception {
  final String message;
  final String? code;
  final Exception? originalException;

  FlowCmdException(
    this.message, {
    this.code,
    this.originalException,
  });

  @override
  String toString() => 'FlowCmdException: $message${code != null ? ' ($code)' : ''}';
}

/// File-related exceptions
class FileException extends FlowCmdException {
  FileException(String message, {Exception? originalException})
      : super(message, code: 'FILE_ERROR', originalException: originalException);
}

/// Process execution exceptions
class ProcessException extends FlowCmdException {
  final int? exitCode;

  ProcessException(
    String message, {
    this.exitCode,
    Exception? originalException,
  }) : super(message, code: 'PROCESS_ERROR', originalException: originalException);
}

/// Import/parsing exceptions
class ImportException extends FlowCmdException {
  ImportException(String message, {Exception? originalException})
      : super(message, code: 'IMPORT_ERROR', originalException: originalException);
}

/// State management exceptions
class StateException extends FlowCmdException {
  StateException(String message, {Exception? originalException})
      : super(message, code: 'STATE_ERROR', originalException: originalException);
}
