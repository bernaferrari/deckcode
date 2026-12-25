import 'dart:io';
import 'dart:isolate';

/// A TODO, FIXME, or HACK added in the uncommitted changes.
class TodoHit {
  final String file;
  final int line;
  final String text;

  const TodoHit({required this.file, required this.line, required this.text});
}

/// A changed file long enough to be worth splitting.
class BigFile {
  final String path;
  final int lines;

  const BigFile(this.path, this.lines);
}

/// What the dealer knows about the repository: enough to deal cards about
/// it and to tell when a goal was met.
class RepoSnapshot {
  final bool isGitRepo;
  final String? branch;

  /// The repository's top-level folder.
  final String? root;
  final String? head;
  final bool headIsCommit;
  final int? changeSignature;
  final String? unstagedStat;
  final int changedFileCount;
  final int stagedFileCount;
  final int untrackedCount;
  final int insertions;
  final int deletions;

  /// Commits not on the upstream yet, or null with no upstream.
  final int? ahead;
  final List<String> changedFiles;

  /// Files in commits that are not on the upstream yet.
  final List<String> unpushedFiles;
  final List<String> conflicted;
  final bool apiChanged;
  final List<TodoHit> todos;
  final List<BigFile> bigFiles;

  const RepoSnapshot({
    this.isGitRepo = false,
    this.branch,
    this.root,
    this.head,
    this.headIsCommit = false,
    this.changeSignature,
    this.unstagedStat,
    this.changedFileCount = 0,
    this.stagedFileCount = 0,
    this.untrackedCount = 0,
    this.insertions = 0,
    this.deletions = 0,
    this.ahead,
    this.changedFiles = const [],
    this.unpushedFiles = const [],
    this.conflicted = const [],
    this.apiChanged = false,
    this.todos = const [],
    this.bigFiles = const [],
  });

  /// The repository's folder name.
  String? get name {
    final root = this.root;
    if (root == null) return null;
    final parts = root.split(Platform.pathSeparator)
      ..removeWhere((p) => p.isEmpty);
    return parts.isEmpty ? null : parts.last;
  }

  bool get hasChanges => changedFileCount > 0 || stagedFileCount > 0;

  /// "+1.1k −305": the same short counts the branch chip shows.
  String get diffStat => '+${shortCount(insertions)} −${shortCount(deletions)}';

  /// 940, 1.1k, 12.4k, 130k.
  static String shortCount(int n) {
    if (n < 1000) return '$n';
    final k = n / 1000;
    return '${k >= 100 ? k.round() : k.toStringAsFixed(1)}k';
  }

  String get shortSummary {
    if (!isGitRepo) return 'No git repo';
    if (!hasChanges) return 'Working tree clean';
    final parts = <String>[
      changedFileCount == 1 ? '1 file' : '$changedFileCount files',
    ];
    if (insertions > 0 || deletions > 0) parts.add(diffStat);
    return parts.join(' · ');
  }
}

/// Reads git state without blocking the UI.
class RepoRadar {
  static const bigFileLines = 600;
  static final _todo = RegExp(r'\b(TODO|FIXME|HACK|XXX)\b[:\s]*(.*)');
  static const _conflictCodes = {'DD', 'AU', 'UD', 'UA', 'DU', 'AA', 'UU'};

  /// Reads the repository on a background isolate: a large working tree
  /// means megabytes of diff to scan, which would stall the UI otherwise.
  static Future<RepoSnapshot> inspect(String? workingDirectory) {
    final wd = workingDirectory ?? Directory.current.path;
    return Isolate.run(() => _inspect(wd));
  }

  /// The diff is only scanned for new TODOs; past this much it is cut short.
  static const _maxDiffChars = 1500000;

  static Future<RepoSnapshot> _inspect(String wd) async {
    Future<ProcessResult> git(List<String> args) =>
        Process.run('git', args, workingDirectory: wd);
    try {
      final branchResult = await git(['symbolic-ref', '--short', '-q', 'HEAD']);
      final branch = branchResult.stdout.toString().trim();

      // Keep checkout identity at worktree scope, but only deal cards and
      // collect change evidence for paths under the selected project.
      Future<ProcessResult> diff(String base, {bool stats = false}) => git([
        '-c',
        'core.quotePath=false',
        'diff',
        base,
        if (stats) '--shortstat' else ...['-U0', '--no-color'],
        '--',
        '.',
      ]);
      final results = await Future.wait([
        git(['rev-parse', 'HEAD']),
        git([
          'status',
          '--porcelain=v1',
          '-z',
          '--untracked-files=all',
          '--',
          '.',
        ]),
        diff('HEAD', stats: true),
        git(['rev-list', '--count', '@{u}..HEAD']),
        diff('HEAD'),
        git(['rev-parse', '--show-toplevel']),
        git(['diff', '--shortstat', '--', '.']),
        git(['reflog', '-1', '--format=%gs', 'HEAD']),
        git(['diff', '--name-only', '-z', '@{u}...HEAD', '--', '.']),
      ]);
      if (results[5].exitCode != 0 || results[1].exitCode != 0) {
        return const RepoSnapshot();
      }
      final root = results[5].stdout.toString().trim();
      final head = results[0].exitCode == 0
          ? results[0].stdout.toString().trim()
          : null;

      // Diff against the empty tree for a repo's first commit.
      if (head == null) {
        results[2] = await diff('--cached', stats: true);
        results[4] = await diff('--cached');
      }
      // Porcelain v1 -z uses raw paths. A rename or copy is followed by a
      // second NUL-delimited field containing the original path.
      final fields = results[1].stdout.toString().split('\x00');
      var staged = 0;
      final untracked = <String>[];
      final changed = <String>[];
      final conflicted = <String>[];
      for (var i = 0; i < fields.length; i++) {
        final line = fields[i];
        if (line.length < 4) continue;
        final code = line.substring(0, 2);
        final path = line.substring(3);
        if (code.contains('R') || code.contains('C')) i++;
        changed.add(path);
        if (code == '??') {
          untracked.add(path);
        } else if (_conflictCodes.contains(code)) {
          conflicted.add(path);
        } else if (code[0] != ' ') {
          staged++;
        }
      }

      final statOut = results[2].stdout.toString();
      final insMatch = RegExp(r'(\d+) insertion').firstMatch(statOut);
      final delMatch = RegExp(r'(\d+) deletion').firstMatch(statOut);
      final ahead = results[3].exitCode == 0
          ? int.tryParse(results[3].stdout.toString().trim())
          : null;

      return RepoSnapshot(
        isGitRepo: true,
        branch: branch.isEmpty ? 'HEAD' : branch,
        root: root,
        head: head,
        // Staging alone does not change the working copy. Include metadata
        // for new files which git diff against HEAD cannot see yet.
        changeSignature: [
          results[4].stdout.toString(),
          for (final path in untracked) ..._fileStamp(root, path),
        ].join('\x00').hashCode,
        headIsCommit: RegExp(
          r'^commit(?: \([^)]+\))?:',
        ).hasMatch(results[7].stdout.toString()),
        unstagedStat: results[6].stdout.toString().trim(),
        changedFileCount: changed.length,
        stagedFileCount: staged,
        untrackedCount: untracked.length,
        insertions: insMatch != null ? int.parse(insMatch.group(1)!) : 0,
        deletions: delMatch != null ? int.parse(delMatch.group(1)!) : 0,
        ahead: ahead,
        changedFiles: changed,
        unpushedFiles: results[8].exitCode != 0
            ? const []
            : results[8].stdout
                  .toString()
                  .split('\x00')
                  .where((path) => path.isNotEmpty)
                  .toList(),
        conflicted: conflicted,
        apiChanged: touchesApi(results[4].stdout.toString()),
        todos: parseAddedTodos(() {
          final diff = results[4].stdout.toString();
          return diff.length > _maxDiffChars
              ? diff.substring(0, _maxDiffChars)
              : diff;
        }()),
        bigFiles: await _bigFiles(root, changed),
      );
    } catch (_) {
      return const RepoSnapshot(isGitRepo: false);
    }
  }

  // A changed declaration is a hint. Only examine changed lines, not
  // surrounding context, and bound the work on generated diffs.
  static bool touchesApi(String diff) {
    final declaration = RegExp(
      r'^[+-](?:export\s+|pub\s+(?:fn|struct|enum|trait)\s+|public\s+|(?:class|enum|typedef|interface|def|func)\s+[A-Za-z]|[A-Z]\w*(?:<[^>]+>)?\??\s+[a-z]\w*\(|(?:void|int|double|bool)\s+[a-z]\w*\()',
      multiLine: true,
    );
    return declaration.hasMatch(
      diff.length > _maxDiffChars ? diff.substring(0, _maxDiffChars) : diff,
    );
  }

  static List<Object> _fileStamp(String root, String path) {
    final stat = File('$root/$path').statSync();
    return [path, stat.size, stat.modified.microsecondsSinceEpoch];
  }

  /// Read just the checkout identity before sending delayed work. A detached
  /// HEAD needs its commit, since different checkouts all report "HEAD".
  static Future<String?> checkout(String directory) async {
    try {
      final branch = await Process.run('git', [
        'symbolic-ref',
        '--short',
        '-q',
        'HEAD',
      ], workingDirectory: directory);
      if (branch.exitCode == 0) return branch.stdout.toString().trim();
      final head = await Process.run('git', [
        'rev-parse',
        '--verify',
        'HEAD',
      ], workingDirectory: directory);
      if (head.exitCode == 0) return 'HEAD@${head.stdout.toString().trim()}';
    } on ProcessException {
      return null;
    }
    return null;
  }

  /// Local branches, most recently committed first.
  static Future<List<String>> branches(String? workingDirectory) async {
    if (workingDirectory == null) return const [];
    try {
      final result = await Process.run('git', [
        'for-each-ref',
        '--sort=-committerdate',
        '--format=%(refname:short)',
        'refs/heads',
      ], workingDirectory: workingDirectory);
      if (result.exitCode != 0) return const [];
      return result.stdout
          .toString()
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Switches to [branch]; returns git's reason when it refuses.
  static Future<String?> switchTo(
    String? workingDirectory,
    String branch,
  ) async {
    if (workingDirectory == null) return 'Open a project folder first.';
    try {
      final result = await Process.run('git', [
        'switch',
        branch,
      ], workingDirectory: workingDirectory);
      if (result.exitCode == 0) return null;
      final lines = result.stderr
          .toString()
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty && !l.startsWith('hint:'))
          .toList();
      return lines.isEmpty
          ? 'git could not switch branches'
          : lines.take(2).join(' ');
    } catch (e) {
      return '$e';
    }
  }

  /// TODOs on added lines of a unified diff with `-U0`.
  static List<TodoHit> parseAddedTodos(String diff, {int max = 8}) {
    final hits = <TodoHit>[];
    String? file;
    var line = 0;
    for (final raw in diff.split('\n')) {
      if (raw.startsWith('+++ ')) {
        file = raw.startsWith('+++ b/') ? raw.substring(6) : null;
      } else if (raw.startsWith('@@')) {
        final m = RegExp(r'\+(\d+)').firstMatch(raw);
        line = m == null ? 0 : int.parse(m.group(1)!);
      } else if (raw.startsWith('+')) {
        final m = _todo.firstMatch(raw);
        if (m != null && file != null) {
          final text = m.group(2)!.trim();
          hits.add(
            TodoHit(
              file: file,
              line: line,
              text: text.isEmpty ? m.group(1)! : text,
            ),
          );
          if (hits.length >= max) break;
        }
        line++;
      }
    }
    return hits;
  }

  /// [paths] are relative to the repository [root], as git prints them.
  static Future<List<BigFile>> _bigFiles(
    String root,
    List<String> paths,
  ) async {
    final out = <BigFile>[];
    final text = RegExp(
      r'\.(dart|ts|tsx|js|jsx|py|go|rs|kt|swift|java|rb|c|cc|cpp|h|cs|vue|svelte)$',
    );
    final candidates = paths
        .where((p) => text.hasMatch(p) && !p.endsWith('.g.dart'))
        .take(60);
    for (final path in candidates) {
      final file = File('$root/$path');
      try {
        if (!await file.exists()) continue;
        if (await file.length() > 2 * 1024 * 1024) continue;
        final count = '\n'.allMatches(await file.readAsString()).length;
        if (count >= bigFileLines) out.add(BigFile(path, count));
      } catch (_) {
        // Binary or unreadable; not a candidate.
      }
    }
    out.sort((a, b) => b.lines.compareTo(a.lines));
    return out;
  }
}
