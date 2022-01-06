import 'dart:convert';
import 'dart:io' as io;
import 'dart:io';

import 'package:dev_cleaner/api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    print("starting");

    // size
    // # files
    // build size
    // build files
    // % each language
    final files =
        io.Directory('./test_files').listSync(recursive: true).reversed;

    final a = getDirectoriesData(files);
    print(a);
  });

  test('Counter value should be incremented 2', () async {
    print((await Process.run('ls', [''], workingDirectory: '..')).stdout);
    print((await Process.run('ls', ['-l'])).stdout);
  });

  test('Pastel', () async {
    // print((await Process.run('pastel', ['list'], runInShell: true)).stdout);
    print((await Process.run('sh', ['-c', 'pastel list'])).stdout);
  });

  test('test process', () async {
    final command =
        r'for i in {1..10}; do echo -n "This is a test in loop $i "; date ; sleep 5; done';

    var process = await Process.start(
      'sh',
      ['-c', command],
    );
    await process.stdout.transform(utf8.decoder).forEach((element) {
      print('element is $element');
    });

    print("process is");
    print(process.stdout);
  });
}
