import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

Future<void> Function(List<String>) fixtureGit(Directory dir) => (args) async {
  final result = await Process.run('git', [
    '-c',
    'user.name=Fixture',
    '-c',
    'user.email=fixture@example.invalid',
    '-c',
    'commit.gpgsign=false',
    ...args,
  ], workingDirectory: dir.path);
  expect(result.exitCode, 0, reason: result.stderr.toString());
};
