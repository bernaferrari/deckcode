import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UpdateRelease {
  final String version;
  final String digest;
  final int size;
  const UpdateRelease(this.version, this.digest, this.size);
  static const repo = 'bernaferrari/deckcode';
  static const asset = 'Deckcode.dmg';

  static List<int> _parts(String version) {
    if (!RegExp(r'^v?\d+\.\d+\.\d+$').hasMatch(version)) {
      throw const FormatException('Unexpected version');
    }
    return version.replaceFirst('v', '').split('.').map(int.parse).toList();
  }

  static UpdateRelease? newer(Map<String, dynamic> json, String current) {
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final version = json['tag_name'] as String;
    final previous = _parts(current);
    final next = _parts(version);
    final diff = [
      for (var i = 0; i < 3; i++) next[i] - previous[i],
    ].where((n) => n != 0).firstOrNull;
    if (diff == null || diff < 0) return null;
    final dmg = (json['assets'] as List).singleWhere((a) => a['name'] == asset);
    final hash = dmg['digest'] as String;
    final bytes = dmg['size'] as int;
    if (!RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(hash) ||
        bytes <= 0 ||
        bytes > 300 * 1024 * 1024) {
      throw const FormatException('Invalid release metadata');
    }
    return UpdateRelease(version, hash.substring(7), bytes);
  }

  Future<bool> matches(File file) async =>
      await file.exists() &&
      await file.length() == size &&
      (await sha256.bind(file.openRead()).first).toString() == digest;

  Future<File> download(HttpClient client) async {
    final root = await getApplicationSupportDirectory();
    final folder = await Directory(
      '${root.path}/Updates',
    ).create(recursive: true);
    final file = File('${folder.path}/Deckcode-$version.dmg');
    if (await matches(file)) return file;
    final url = Uri.https(
      'github.com',
      '/$repo/releases/download/$version/$asset',
    );
    final response = await (await client.getUrl(
      url,
    )).close().timeout(const Duration(seconds: 30));
    if (response.statusCode != 200 ||
        response.redirects.any(
          (r) => r.location.hasScheme && r.location.scheme != 'https',
        )) {
      throw const HttpException('Download unavailable');
    }
    final partial = File('${file.path}.part');
    try {
      var count = 0;
      final sink = partial.openWrite();
      try {
        await sink.addStream(
          response.timeout(const Duration(seconds: 30)).map((bytes) {
            count += bytes.length;
            if (count > size) throw const FormatException('Unexpected size');
            return bytes;
          }),
        );
      } finally {
        await sink.close();
      }
      if (!await matches(partial)) {
        throw const FormatException('Checksum mismatch');
      }
      return await partial.rename(file.path);
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }
}

class Updates {
  static const enabled = 'updates.download';
  static const lastCheck = 'updates.checked';
  static const channel = MethodChannel('deckcode/window');
  static Future<File?>? _pending;
  static Future<File?> check() =>
      _pending ??= _fetch().whenComplete(() => _pending = null);
  static Future<File?> _fetch() async {
    final version = await channel.invokeMethod<String>('version');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12)
      ..userAgent = 'Deckcode/$version';
    try {
      final request = await client.getUrl(
        Uri.https(
          'api.github.com',
          '/repos/${UpdateRelease.repo}/releases/latest',
        ),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != 200) {
        throw const HttpException('Release feed unavailable');
      }
      final json = jsonDecode(
        await utf8.decoder
            .bind(response)
            .join()
            .timeout(const Duration(seconds: 15)),
      );
      final release = UpdateRelease.newer(json, version!);
      if (release == null) return null;
      return await release.download(client);
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> onLaunch(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(enabled) != true) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - (prefs.getInt(lastCheck) ?? 0) <
        const Duration(days: 1).inMilliseconds) {
      return;
    }
    try {
      final file = await check();
      await prefs.setInt(lastCheck, now);
      if (file == null || !context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Deckcode update downloaded'),
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: 'Show in Finder',
            onPressed: () => reveal(file),
          ),
        ),
      );
    } catch (_) {
      /* A failed background check should never interrupt a session. */
    }
  }

  static Future<void> reveal(File file) =>
      channel.invokeMethod('reveal', file.path);
}

class UpdatePanel extends StatefulWidget {
  const UpdatePanel({super.key});
  @override
  State<UpdatePanel> createState() => _UpdatePanelState();
}

class _UpdatePanelState extends State<UpdatePanel> {
  bool enabled = false, busy = false;
  String? status;
  File? ready;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) {
        setState(() => enabled = prefs.getBool(Updates.enabled) ?? false);
      }
    });
  }

  Future<void> check() async {
    setState(() {
      busy = true;
      status = 'Checking GitHub and downloading any new version…';
      ready = null;
    });
    try {
      final file = await Updates.check();
      if (mounted) {
        setState(() {
          ready = file;
          status = file == null
              ? 'You have the latest release.'
              : 'Download verified. Open the disk image and drag Deckcode to Applications.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => status =
              'Could not check or verify the download. Try again later.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Automatically download updates'),
        subtitle: const Text(
          'Check GitHub on launch at most once a day. You choose when to install the unsigned disk image.',
        ),
        value: enabled,
        onChanged: (value) async {
          setState(() => enabled = value);
          await (await SharedPreferences.getInstance()).setBool(
            Updates.enabled,
            value,
          );
        },
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: busy ? null : check,
        child: const Text('Check and download now'),
      ),
      if (status != null)
        Padding(padding: const EdgeInsets.only(top: 16), child: Text(status!)),
      if (ready case final file?)
        TextButton(
          onPressed: () => Updates.reveal(file),
          child: const Text('Show in Finder'),
        ),
    ],
  );
}
