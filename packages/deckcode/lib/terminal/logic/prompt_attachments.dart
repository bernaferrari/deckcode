import 'dart:io';
import 'package:path/path.dart' as p;

/// Resolves explicit file and folder mentions for the composer and the prompt.
class PromptAttachments {
  static final _mentions = RegExp(r'(?<![\w@])@(folder:[^\s]+|[\w./\\-]+)');
  // Examples and terminal output are literal text, not attachment requests.
  static final _code = RegExp(r'(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)', dotAll: true);
  static String outsideCode(String input) => input.replaceAll(_code, ' ');

  static Iterable<String> mentions(String input) => _mentions
      .allMatches(outsideCode(input))
      .map((m) => m[1]!)
      .where((token) => token != 'git')
      .toSet();

  static bool _excluded(String path) {
    final lower = path.toLowerCase();
    return p.split(lower).contains('.git') ||
        [
          '.env',
          'id_rsa',
          'id_ed25519',
          'id_ecdsa',
          'id_dsa',
          '.pem',
          'credentials',
          'secrets',
        ].any(lower.contains);
  }

  final files = <String>[];
  final _context = StringBuffer();
  String get context => _context.toString();

  static Future<PromptAttachments> resolve(
    Iterable<String> mentions,
    String? cwd,
  ) async {
    final result = PromptAttachments();
    if (mentions.isEmpty) return result;
    if (cwd == null || cwd.isEmpty) {
      result._context.writeln('[Open a project folder to attach files.]');
      return result;
    }
    String root;
    try {
      root = await Directory(cwd).resolveSymbolicLinks();
    } on FileSystemException {
      result._context.writeln('[Project folder unavailable.]');
      return result;
    }
    for (final token in mentions) {
      final folder = token.startsWith('folder:');
      final name = folder ? token.substring(7) : token;
      final path = p.normalize(p.join(root, name));
      try {
        final resolved = await File(path).resolveSymbolicLinks();
        if (resolved != root && !p.isWithin(root, resolved)) {
          result._context.writeln(
            '<file path="$name">[Skipped: outside project]</file>',
          );
          continue;
        }
        if (_excluded(path) || _excluded(resolved)) {
          result._context.writeln(
            '<file path="$name">[Skipped: potentially sensitive file]</file>',
          );
          continue;
        }
        if (folder) {
          await result._folder(Directory(resolved), name);
        } else {
          final file = File(resolved);
          if (await file.length() >= 100 * 1024) {
            result._context.writeln(
              '<file path="$name">[File too large: exceeds 100 KB]</file>',
            );
          } else {
            await result._read(file, name, name, 100 * 1024);
          }
        }
      } on FileSystemException {
        // The user may still be typing the path.
      }
    }
    return result;
  }

  Future<int> _read(File file, String name, String display, int limit) async {
    try {
      final length = await file.length();
      if (length >= limit) return -1;
      final text = await file.readAsString();
      if (text.contains('\u0000')) return -1;
      files.add(display);
      _context.writeln('<file path="$name">\n$text\n</file>');
      return length;
    } on FormatException {
      return -1;
    } on FileSystemException {
      return -1;
    }
  }

  Future<void> _folder(Directory root, String name) async {
    var count = 0;
    var remaining = 50 * 1024;
    if (!await root.exists()) return;
    _context.writeln('<folder path="$name">');
    final dirs = [root];
    while (dirs.isNotEmpty && count < 20 && remaining > 0) {
      final List<FileSystemEntity> entries;
      try {
        entries = await dirs.removeLast().list(followLinks: false).toList();
      } on FileSystemException {
        _context.writeln('<!-- Skipped unavailable directory -->');
        continue;
      }
      entries.sort((a, b) => a.path.compareTo(b.path));
      for (final entry in entries) {
        if (_excluded(entry.path)) continue;
        if (entry is Directory) {
          dirs.add(entry);
        } else if (entry is File &&
            !{
              '.png',
              '.jpg',
              '.ico',
              '.ttf',
            }.contains(p.extension(entry.path).toLowerCase())) {
          final relative = p.relative(entry.path, from: root.path);
          final bytes = await _read(
            entry,
            relative,
            p.normalize(p.join(name, relative)),
            remaining.clamp(0, 10 * 1024),
          );
          if (bytes >= 0) {
            remaining -= bytes;
            if (++count == 20) break;
          }
        }
      }
    }
    if (count == 20) _context.writeln('<!-- Folder limited to 20 files -->');
    _context.writeln('</folder>');
  }
}
