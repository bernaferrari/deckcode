/// Reads shell commands an agent reports: which ones check the code, which
/// ones change it, and which files they show.
library;

final _toolPrefix = RegExp(
  r'^(?:run_command|bash|shell|terminal|exec_command)\s*[·:]\s*',
  caseSensitive: false,
);

/// The command itself, without the label ACP tools put in front of it.
String toolCommand(String title) {
  final command = title.trim().replaceFirst(_toolPrefix, '');
  return command.length >= 2 && command.startsWith('`') && command.endsWith('`')
      ? command.substring(1, command.length - 1)
      : command;
}

/// Sending output elsewhere does not change whether a command passed.
final _redirect = RegExp(r'\s*(?:\d?>&\d|(?:&|\d)?>>?\s*[^\s;&|]+)');

/// What may come before a tool: variables, `time`, and version runners.
final _wrapper = RegExp(
  r'^(?:env\s+|time\s+|[A-Za-z_]\w*=\S*\s+|fvm\s+|bundle\s+exec\s+|'
  r'(?:uv|poetry|pipenv|hatch|rye)\s+run\s+|'
  r'npx\s+(?:--yes\s+|-y\s+)?|bunx\s+|(?:pnpm|yarn|npm)\s+exec\s+(?:--\s+)?)',
);

final _check = RegExp(
  r'^(?:'
  r'(?:flutter|dart)\s+(?:test|analyze)|'
  r'cargo\s+(?:test|check|clippy|nextest)|go\s+(?:test|vet)|'
  r'(?:python3?\s+-m\s+)?(?:pytest|unittest|mypy)|tox|nox|pyright|flake8|'
  r'ruff\s+check|'
  r'jest|vitest|mocha|ava|tsc|eslint|playwright\s+test|cypress\s+run|'
  r'(?:npm|pnpm|yarn|bun)\s+(?:(?:--prefix|--filter|--cwd|-C|-F)[\s=]\S+\s+)*'
  r'(?:run\s+)?(?:test|lint|check|typecheck|type-check)(?:[:-][\w:-]+)?|'
  r'(?:deno|mix|sbt|zig|swift|dotnet)\s+(?:test|check|lint)|'
  r'(?:make|just)\s+(?:test|lint|check)[\w:-]*|'
  r'(?:gradle|\./gradlew)\s+[\w:]*(?:test|lint|check)\w*|'
  r'(?:mvn|\./mvnw)\s+(?:-\S+\s+)*(?:test|verify)|'
  r'xcodebuild\s+(?:\S+\s+)*test|'
  r'rspec|rubocop|phpunit|ctest|'
  r'golangci-lint\s+run|swiftlint|shellcheck'
  r')(?=\s|$)',
  caseSensitive: false,
);

/// Asks a tool about itself, or lists work without doing it.
final _runsNothing = RegExp(
  r'''\s(?:--help|-h|--version|--listTests|--list|--collect-only|--co|'''
  r'''--dry-run|--no-run|--showConfig|--print-config|--init)(?:[\s=]|$)|'''
  r'''^(?:eslint|tsc|jest|vitest)\s+-v\s*$|'''
  r'''\s-run[\s=]['"]?(?:XXX|NONE|\^\$)''',
);

// Only && propagates failure from every step.
final _changeDirectory = RegExp(
  r"""^cd[ \t]+(?:--[ \t]+)?(?:[^\s'";&|]+|'[^']+'|"[^"]+")$""",
);

String _unwrap(String step) {
  var rest = step.trim();
  for (
    var match = _wrapper.firstMatch(rest);
    match != null;
    match = _wrapper.firstMatch(rest)
  ) {
    rest = rest.substring(match.end);
  }
  return rest;
}

bool _isCheck(String step) {
  final command = _unwrap(step);
  return _check.hasMatch(command) && !_runsNothing.hasMatch(command);
}

/// Names a check, including the directory it ran in, so a later run of the
/// same one can replace it.
String checkKey(String title) =>
    toolCommand(title).replaceAll(_redirect, '').trim();

/// The command passes only if its checks pass. Anything that can hide a
/// failure, such as a pipe or `|| true`, does not count.
bool looksLikeVerification(String title) {
  final command = checkKey(title);
  if (RegExp(r'[;|\r\n]').hasMatch(command)) return false;
  // A fixer changes the code it judges, so something else has to check it.
  if (RegExp(r'\s--fix\b').hasMatch(command)) return false;
  final steps = command.split('&&').map((step) => step.trim()).toList();
  for (final (i, step) in steps.indexed) {
    if (step.contains('&')) return false;
    if (i < steps.length - 1 && _changeDirectory.hasMatch(step)) continue;
    if (!_isCheck(step)) return false;
  }
  return true;
}

List<String> _steps(String title) => [
  for (final step in toolCommand(title).split(RegExp(r'&&|[;|\n]')))
    if (step.trim().isNotEmpty) _unwrap(step),
];

/// A failure here is a failed check, even if a pass would prove nothing.
bool includesCheck(String title) =>
    looksLikeVerification(title) ||
    _steps(title).any((step) => _isCheck(step.replaceAll(_redirect, ''))) ||
    _steps(title).any(_build.hasMatch);

final _build = RegExp(
  r'^(?:(?:flutter|cargo|go|swift|dotnet|gradle|\./gradlew|xcodebuild)\s+'
  r'(?:\S+\s+)*build|(?:npm|pnpm|yarn|bun)\s+(?:run\s+)?build)(?:[\s:]|$)',
);

final _changesFiles = RegExp(
  r'^(?:(?:g?sed|perl)\s+(?:\S+\s+)*-\w*i|'
  r'git\s+(?:-C\s+\S+\s+)?(?:apply|am|checkout|switch|restore|reset|stash|'
  r'revert|merge|rebase|cherry-pick|pull|clean|rm|mv)\b|'
  r'patch\b|mv\b|cp\b|rm\b|truncate\b|'
  r'dart\s+fix\b.*--apply|dart\s+format\b(?!.*(?:-o|--output)[\s=]?(?:none|show))|'
  r'gofmt\b.*\s-\w*w|go\s+fmt\b|cargo\s+(?:fmt\b(?!.*--check)|fix\b)|'
  r'black\b(?!.*--check)|ruff\s+format\b(?!.*--check)|'
  r'prettier\b.*(?:--write|\s-w\b)|\S+(?:\s+\S+)*\s--fix\b)',
);
final _temporary = RegExp(r'''^['"]?(?:/dev/|/tmp/|/private/tmp/|\$TMP)''');
final _writes = RegExp(r'^(?:cat|echo|printf)\b.*?(?<![\d&])>>?\s*(\S+)');
final _tee = RegExp(r'^tee\s+(?:-a\s+)?(\S+)');

/// The command rewrites files in the project. A script that does so out of
/// sight cannot be recognized from its command line.
bool changesFiles(String title) => _steps(title).any((step) {
  final target = (_writes.firstMatch(step) ?? _tee.firstMatch(step))?[1];
  if (target != null) return !_temporary.hasMatch(target);
  return _changesFiles.hasMatch(step);
});

final _path = RegExp(r'[\w@+.~/-]*\w');
final _fileLike = RegExp(
  r'(?:\.[A-Za-z]\w{0,9}|(?:^|/)(?:[A-Z][a-z]+file|LICENSE|CODEOWNERS|'
  r'gradlew|\.\w[\w.-]*))$',
);

/// Paths written in [text], such as `lib/cart.dart` or `Dockerfile`.
Set<String> pathsIn(String text) => {
  for (final match in _path.allMatches(text))
    if (_fileLike.hasMatch(match[0]!)) match[0]!.replaceFirst('./', ''),
};

/// The same file, when one side is written from another folder.
bool samePath(String a, String b) =>
    a == b || a.endsWith('/$b') || b.endsWith('/$a');

final _shows = RegExp(r'^(?:cat|bat|head|tail|less|more|nl|sed\s+-n)\s');
final _diff = RegExp(
  r'^git\s+(?:-C\s+\S+\s+)?(?:--no-pager\s+)?(?:diff|show)\b',
);
final _diffSummary = RegExp(
  r'--(?:stat|shortstat|numstat|name-only|name-status|summary|quiet)\b',
);
final _diffHeader = RegExp(
  r'^(?:\+\+\+ b/|diff --git a/.+? b/)(.+)$',
  multiLine: true,
);

/// Files whose contents the command printed: ones it read, and ones in the
/// diff it showed.
Set<String> filesShown(String title, String? output) {
  final files = <String>{};
  for (final step in _steps(title)) {
    if (_shows.hasMatch(step) && !step.contains('>')) {
      files.addAll(pathsIn(step));
    }
    if (_diff.hasMatch(step) && !_diffSummary.hasMatch(step)) {
      files.addAll(pathsIn(step));
      for (final header in _diffHeader.allMatches(output ?? '')) {
        files.add(header[1]!.trim());
      }
    }
  }
  return files;
}
