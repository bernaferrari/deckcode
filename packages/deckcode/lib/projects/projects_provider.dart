import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A folder sessions run in.
class Project {
  final String path;

  const Project(this.path);

  String get name {
    final parts = path.split('/').where((p) => p.isNotEmpty);
    return parts.isEmpty ? '/' : parts.last;
  }

  /// The path with the home folder written as `~`.
  String get shortPath {
    final home = Platform.environment['HOME'];
    if (home != null && path.startsWith(home)) {
      return '~${path.substring(home.length)}';
    }
    return path;
  }

  @override
  bool operator ==(Object other) => other is Project && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

class ProjectsNotifier extends Notifier<List<Project>> {
  static const _key = 'projects_v1';

  @override
  List<Project> build() {
    Future.microtask(_load);
    return const [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_key) ?? const [];
    final merged = {...state, ...saved.map(Project.new)};
    state = merged.where((p) => Directory(p.path).existsSync()).toList();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [for (final p in state) p.path]);
  }

  /// Adds [path] (most recent first) and returns it as a project.
  Project add(String path) {
    final project = Project(path);
    state = [project, ...state.where((p) => p != project)];
    _save();
    return project;
  }

  void remove(Project project) {
    state = state.where((p) => p != project).toList();
    _save();
  }
}

final projectsProvider = NotifierProvider<ProjectsNotifier, List<Project>>(
  ProjectsNotifier.new,
);

/// The folder new sessions use when nothing else is chosen.
String defaultProjectPath() {
  final cwd = Directory.current.path;
  if (cwd != '/') return cwd;
  return Platform.environment['HOME'] ?? cwd;
}

/// The git branch of a project, refreshed when asked again.
final projectBranchProvider = FutureProvider.family<String?, String>((
  ref,
  path,
) async {
  // One cheap call: the sidebar only needs the branch name.
  try {
    final result = await Process.run('git', [
      'symbolic-ref',
      '--short',
      '-q',
      'HEAD',
    ], workingDirectory: path);
    if (result.exitCode != 0) return null;
    final branch = result.stdout.toString().trim();
    return branch.isEmpty || branch == 'HEAD' ? null : branch;
  } catch (_) {
    return null;
  }
});

/// Where projects usually keep their icon, best first. Checked at the root
/// and, for monorepos, one level into `apps/` and `packages/`.
const _iconCandidates = [
  'favicon.png',
  'favicon.ico',
  'icon.png',
  'logo.png',
  'public/favicon.png',
  'public/favicon.ico',
  'public/apple-touch-icon.png',
  'public/icon.png',
  'public/logo.png',
  'static/favicon.png',
  'static/favicon.ico',
  'app/icon.png',
  'app/favicon.ico',
  'app/apple-icon.png',
  'src/app/icon.png',
  'src/app/favicon.ico',
  'assets/icon.png',
  'assets/logo.png',
  'assets/icon/icon.png',
  'resources/icon.png',
  'build/icon.png',
  '.github/logo.png',
  'docs/logo.png',
  // Flutter
  'web/favicon.png',
  'web/icons/Icon-192.png',
  'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_128.png',
  'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png',
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png',
];

/// The project's own icon (its favicon or app icon), found the way editors
/// like opencode do: by looking in the places frameworks put one.
final projectIconProvider = FutureProvider.family<File?, String>((
  ref,
  path,
) async {
  Future<File?> firstIn(String dir) async {
    for (final candidate in _iconCandidates) {
      final file = File('$dir/$candidate');
      if (await file.exists() && await file.length() > 0) return file;
    }
    return null;
  }

  final atRoot = await firstIn(path);
  if (atRoot != null) return atRoot;
  for (final group in const ['apps', 'packages']) {
    final dir = Directory('$path/$group');
    if (!await dir.exists()) continue;
    final children = await dir
        .list()
        .where((e) => e is Directory)
        .take(24)
        .toList();
    children.sort((a, b) => a.path.compareTo(b.path));
    for (final child in children) {
      final found = await firstIn(child.path);
      if (found != null) return found;
    }
  }
  return null;
});
