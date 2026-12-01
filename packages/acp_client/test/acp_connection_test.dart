import 'dart:io';

import 'package:acp_client/acp_client.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  // Under `flutter test` the running executable is flutter_tester, which
  // can't `run` a script, so fall back to the dart on PATH.
  final self = Platform.resolvedExecutable;
  final dart = RegExp(r'dart(\.exe)?$').hasMatch(self) ? self : 'dart';
  final agentScript = File('test/fake_agent.dart').absolute.path;

  setUp(() => tmp = Directory.systemTemp.createTempSync('acp_test'));
  tearDown(() => tmp.deleteSync(recursive: true));

  AcpConnection connect({
    required Future<String?> Function(Map<String, dynamic>) onPermission,
    Map<String, String> env = const {},
  }) => AcpConnection(
    command: dart,
    args: ['run', agentScript],
    env: env,
    workingDirectory: tmp.path,
    handler: LocalAcpClientHandler(
      workingDirectory: tmp.path,
      onPermission: onPermission,
    ),
  );

  test('runs a full turn: fs, permission, terminal and updates', () async {
    File('${tmp.path}/note.txt').writeAsStringSync('hello');
    final permissions = <Map<String, dynamic>>[];
    final conn = connect(
      onPermission: (p) async {
        permissions.add(p);
        return 'yes';
      },
    );
    final updates = <String>[];
    conn.onUpdate.listen(
      (m) => updates.add('${(m['params'] as Map)['update']['sessionUpdate']}'),
    );

    final init = await conn.initialize();
    expect(init['agentInfo']['title'], 'Fake Agent');

    expect(await conn.createSession(cwd: tmp.path), 'sess-1');
    expect(conn.modes.map((m) => m.id), ['ask', 'code']);
    expect(conn.currentModeId, 'ask');

    final result = await conn.prompt('note.txt');
    expect(result['stopReason'], 'end_turn');
    expect(File('${tmp.path}/note.txt').readAsStringSync(), 'HELLO');
    expect(permissions.single['options'], hasLength(2));
    expect(
      updates,
      containsAllInOrder([
        'plan',
        'tool_call',
        'tool_call_update',
        'agent_thought_chunk',
        'agent_message_chunk',
      ]),
    );

    await conn.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a dismissed permission is reported as cancelled', () async {
    File('${tmp.path}/note.txt').writeAsStringSync('hello');
    final conn = connect(onPermission: (_) async => null);
    await conn.initialize();
    await conn.createSession();
    final result = await conn.prompt('note.txt');
    expect(result['stopReason'], 'refusal');
    expect(File('${tmp.path}/note.txt').readAsStringSync(), 'hello');
    await conn.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('signs in with the agent auth method and retries', () async {
    final conn = connect(
      onPermission: (_) async => null,
      env: {'FAKE_NEEDS_AUTH': '1'},
    );
    await conn.initialize();
    expect(await conn.createSession(), 'sess-1');
    await conn.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'restores a supported session and reports a missing saved session',
    () async {
      final conn = connect(
        onPermission: (_) async => null,
        env: {'FAKE_RESTORE': '1'},
      );
      addTearDown(conn.close);
      await conn.initialize();
      expect(await conn.restoreSession('missing', cwd: tmp.path), isFalse);
      expect(await conn.restoreSession('previous', cwd: tmp.path), isTrue);
      expect(conn.sessionId, 'previous');
      expect(conn.currentModeId, 'code');
    },
  );

  test('reports a missing executable clearly', () async {
    final conn = AcpConnection(
      command: 'definitely-not-an-agent-xyz',
      handler: LocalAcpClientHandler(
        workingDirectory: tmp.path,
        onPermission: (_) async => null,
      ),
    );
    await expectLater(
      conn.initialize(),
      throwsA(
        isA<AcpError>().having((e) => e.message, 'message', contains('PATH')),
      ),
    );
  });

  group('AcpRegistryAgent', () {
    test('parses npx, uvx and binary distributions', () {
      final npx = AcpRegistryAgent.fromJson({
        'id': 'codex-acp',
        'name': 'Codex',
        'version': '1.0.0',
        'description': 'OpenAI',
        'distribution': {
          'npx': {'package': '@agentclientprotocol/codex-acp@1.0.0'},
        },
      });
      expect(npx.isSupportedHere, isTrue);
      expect(npx.needsDownload, isFalse);

      final binary = AcpRegistryAgent.fromJson({
        'id': 'goose',
        'name': 'goose',
        'version': '1.0.0',
        'distribution': {
          'binary': {
            AcpRegistryAgent.platformKey!: {
              'archive': 'https://example.com/goose.tar.gz',
              'cmd': './goose',
              'args': ['acp'],
            },
          },
        },
      });
      expect(binary.isSupportedHere, isTrue);
      expect(binary.needsDownload, isTrue);

      final elsewhere = AcpRegistryAgent.fromJson({
        'id': 'x',
        'name': 'X',
        'distribution': {
          'binary': {
            'plan9-mips': {'archive': 'a', 'cmd': 'x'},
          },
        },
      });
      expect(elsewhere.isSupportedHere, isFalse);
    });
  });

  group('AgentConfig', () {
    test('splits command lines with quotes', () {
      expect(AgentConfig.splitCommandLine('npx -y "my agent" --acp'), [
        'npx',
        '-y',
        'my agent',
        '--acp',
      ]);
    });

    test('round-trips env and registry id', () {
      const config = AgentConfig(
        id: 'a',
        name: 'A',
        command: 'a',
        env: {'K': 'V'},
        registryId: 'reg',
      );
      final back = AgentConfig.fromJson(config.toJson());
      expect(back.env, {'K': 'V'});
      expect(back.registryId, 'reg');
      expect(back.protocol, AgentProtocol.acp);
    });
  });
}
