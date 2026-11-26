import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'acp_local_handler.dart';

/// How to start an agent process.
class AcpLaunch {
  final String command;
  final List<String> args;
  final Map<String, String> env;

  const AcpLaunch(this.command, [this.args = const [], this.env = const {}]);
}

/// One agent from the ACP Registry.
///
/// See https://agentclientprotocol.com/get-started/registry
class AcpRegistryAgent {
  static const registryUrl =
      'https://cdn.agentclientprotocol.com/registry/v1/latest/registry.json';

  final String id;
  final String name;
  final String version;
  final String description;
  final String? repository;
  final Map<String, dynamic> distribution;

  const AcpRegistryAgent({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.distribution,
    this.repository,
  });

  factory AcpRegistryAgent.fromJson(Map<String, dynamic> json) =>
      AcpRegistryAgent(
        id: json['id'].toString(),
        name: json['name']?.toString() ?? json['id'].toString(),
        version: json['version']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        repository: json['repository'] as String?,
        distribution:
            (json['distribution'] as Map?)?.cast<String, dynamic>() ?? const {},
      );

  static Future<List<AcpRegistryAgent>> fetch({
    String url = registryUrl,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('Registry returned ${response.statusCode}');
      }
      final body = await response.transform(utf8.decoder).join();
      final json = jsonDecode(body);
      final list = json is Map ? json['agents'] : json;
      return [
        for (final a in (list as List?) ?? const [])
          if (a is Map) AcpRegistryAgent.fromJson(a.cast<String, dynamic>()),
      ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } finally {
      client.close();
    }
  }

  /// Registry platform key for this machine, e.g. `darwin-aarch64`.
  static String? get platformKey => switch (Abi.current()) {
    Abi.macosArm64 => 'darwin-aarch64',
    Abi.macosX64 => 'darwin-x86_64',
    Abi.linuxArm64 => 'linux-aarch64',
    Abi.linuxX64 => 'linux-x86_64',
    Abi.windowsArm64 => 'windows-aarch64',
    Abi.windowsX64 => 'windows-x86_64',
    _ => null,
  };

  Map<String, dynamic>? get _binaryTarget {
    final binary = distribution['binary'];
    final key = platformKey;
    if (binary is! Map || key == null) return null;
    return (binary[key] as Map?)?.cast<String, dynamic>();
  }

  List<String> _args(Map? m) => [
    for (final a in (m?['args'] as List?) ?? const []) a.toString(),
  ];

  Map<String, String> _env(Map? m) =>
      (m?['env'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? const {};

  /// Whether this agent can run here at all.
  bool get isSupportedHere =>
      distribution.containsKey('npx') ||
      distribution.containsKey('uvx') ||
      _binaryTarget != null;

  bool get needsDownload =>
      !distribution.containsKey('npx') &&
      !distribution.containsKey('uvx') &&
      _binaryTarget != null;

  /// Resolves a launch that works without downloading anything, or `null`
  /// when the agent must be installed first with [install].
  Future<AcpLaunch?> resolveLaunch() async {
    final npx = distribution['npx'];
    if (npx is Map && await ShellEnvironment.which('npx') != null) {
      return AcpLaunch('npx', [
        '-y',
        '${npx['package']}',
        ..._args(npx),
      ], _env(npx));
    }
    final uvx = distribution['uvx'];
    if (uvx is Map && await ShellEnvironment.which('uvx') != null) {
      return AcpLaunch('uvx', ['${uvx['package']}', ..._args(uvx)], _env(uvx));
    }
    final target = _binaryTarget;
    if (target != null) {
      final installed = _installedExecutable(target);
      if (installed != null) {
        return AcpLaunch(installed, _args(target), _env(target));
      }
      final name = '${target['cmd']}'.split('/').last;
      final onPath = await ShellEnvironment.which(name);
      if (onPath != null) return AcpLaunch(onPath, _args(target), _env(target));
    }
    return null;
  }

  static Directory get installRoot {
    final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
    final base = Platform.isMacOS
        ? '$home/Library/Application Support/Deckcode/agents'
        : '$home/.local/share/deckcode/agents';
    return Directory(base);
  }

  Directory get _installDir => Directory('${installRoot.path}/$id/$version');

  String? _installedExecutable(Map<String, dynamic> target) {
    final exe = File('${_installDir.path}/${target['cmd']}');
    return exe.existsSync() ? exe.absolute.path : null;
  }

  /// Downloads and unpacks the binary distribution for this machine.
  Future<AcpLaunch> install({void Function(String status)? onStatus}) async {
    final target = _binaryTarget;
    if (target == null) {
      throw StateError(
        '$name has no build for ${platformKey ?? 'this machine'}',
      );
    }
    final existing = _installedExecutable(target);
    if (existing != null)
      return AcpLaunch(existing, _args(target), _env(target));

    final url = Uri.parse(target['archive'].toString());
    final dir = _installDir..createSync(recursive: true);
    final archive = File('${dir.path}/${url.pathSegments.last}');

    onStatus?.call('Downloading $name $version');
    final client = HttpClient();
    try {
      final request = await client.getUrl(url);
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('Download failed (${response.statusCode})');
      }
      await response.pipe(archive.openWrite());
    } finally {
      client.close();
    }

    final expected = target['sha256']?.toString().toLowerCase();
    if (expected != null && !Platform.isWindows) {
      onStatus?.call('Verifying');
      final sum = await Process.run('shasum', ['-a', '256', archive.path]);
      final actual = sum.stdout
          .toString()
          .split(' ')
          .first
          .trim()
          .toLowerCase();
      if (actual != expected) {
        dir.deleteSync(recursive: true);
        throw StateError('Checksum mismatch for $name');
      }
    }

    onStatus?.call('Unpacking');
    final file = archive.path.toLowerCase();
    final ProcessResult unpack;
    if (file.endsWith('.zip')) {
      unpack = await Process.run('unzip', [
        '-oq',
        archive.path,
        '-d',
        dir.path,
      ]);
    } else if (file.endsWith('.tar.gz') ||
        file.endsWith('.tgz') ||
        file.endsWith('.tar.bz2') ||
        file.endsWith('.tbz2') ||
        file.endsWith('.tar.xz')) {
      unpack = await Process.run('tar', ['-xf', archive.path, '-C', dir.path]);
    } else {
      final exe = File('${dir.path}/${target['cmd']}');
      exe.parent.createSync(recursive: true);
      archive.renameSync(exe.path);
      unpack = ProcessResult(0, 0, '', '');
    }
    if (unpack.exitCode != 0) {
      throw StateError('Could not unpack $name: ${unpack.stderr}');
    }
    if (archive.existsSync()) archive.deleteSync();

    final exe = File('${dir.path}/${target['cmd']}');
    if (!exe.existsSync()) {
      throw StateError('$name archive did not contain ${target['cmd']}');
    }
    if (!Platform.isWindows) await Process.run('chmod', ['+x', exe.path]);
    return AcpLaunch(exe.absolute.path, _args(target), _env(target));
  }
}
