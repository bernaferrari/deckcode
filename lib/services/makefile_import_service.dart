import 'dart:io';

import 'package:dev_cleaner/data/home_group.dart';
import 'package:dev_cleaner/services/makefile_parser.dart';
import 'package:file_selector/file_selector.dart';

/// Service for importing Makefiles and converting them to FlowCmd workflows
class MakefileImportService {
  /// Select a Makefile from the file system
  static Future<File?> selectMakefileFile() async {
    try {
      const typeGroup = XTypeGroup(
        label: 'Makefile',
        extensions: ['', 'makefile'],
        mimeTypes: ['text/plain'],
        uniformTypeIdentifiers: ['public.plain-text'],
      );

      final xfile = await openFile(
        acceptedTypeGroups: [typeGroup],
      );

      if (xfile != null) {
        return File(xfile.path);
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  /// Import a Makefile and return parsed groups
  static Future<ImportResult> importMakefile(File file) async {
    try {
      // Check file exists
      if (!await file.exists()) {
        return ImportResult(
          success: false,
          groups: [],
          errorMessage: 'File does not exist: ${file.path}',
        );
      }

      // Read file content
      final content = await file.readAsString();

      if (content.isEmpty) {
        return ImportResult(
          success: false,
          groups: [],
          errorMessage: 'Makefile is empty',
        );
      }

      // Validate it looks like a Makefile
      if (!MakefileParser.looksLikeMakefile(content)) {
        return ImportResult(
          success: false,
          groups: [],
          errorMessage:
              'File does not appear to be a valid Makefile.\n\nLooking for targets like:\n  build:\n  \t@echo "Building..."',
        );
      }

      // Parse the Makefile
      final parseResult = MakefileParser.parseMakefile(content);

      if (!parseResult.isSuccess) {
        return ImportResult(
          success: false,
          groups: [],
          errorMessage: 'Failed to parse Makefile:\n${parseResult.errorMessage}',
        );
      }

      return ImportResult(
        success: true,
        groups: parseResult.groups,
        fileName: file.path.split('/').last,
        targetCount: parseResult.groups.isEmpty
            ? 0
            : parseResult.groups[0].items.length,
      );
    } catch (e) {
      return ImportResult(
        success: false,
        groups: [],
        errorMessage: 'Error reading file: $e',
      );
    }
  }

  /// Import Makefile from a file path
  static Future<ImportResult> importMakefileFromPath(String filePath) async {
    final file = File(filePath);
    return importMakefile(file);
  }

  /// Quick import - select file and parse in one step
  static Future<ImportResult> quickImport() async {
    try {
      final file = await selectMakefileFile();
      if (file == null) {
        return ImportResult(
          success: false,
          groups: [],
          errorMessage: 'No file selected',
        );
      }

      return await importMakefile(file);
    } catch (e) {
      return ImportResult(
        success: false,
        groups: [],
        errorMessage: 'Error selecting file: $e',
      );
    }
  }
}

/// Result of a Makefile import operation
class ImportResult {
  final bool success;
  final List<HomeGroup> groups;
  final String? errorMessage;
  final String? fileName;
  final int? targetCount;

  ImportResult({
    required this.success,
    required this.groups,
    this.errorMessage,
    this.fileName,
    this.targetCount,
  });

  /// User-friendly success message
  String get successMessage {
    if (!success) return errorMessage ?? 'Unknown error';
    return 'Successfully imported $targetCount targets from $fileName';
  }
}
