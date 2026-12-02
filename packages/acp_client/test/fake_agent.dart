// A tiny ACP agent used by the tests. It reads a file through the client,
// asks for permission to write it, streams a plan and a reply, and finishes.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

var _nextId = 1000;
final _pending = <int, Completer<dynamic>>{};

void send(Map<String, dynamic> m) => stdout.writeln(jsonEncode(m));

Future<dynamic> request(String method, Map<String, dynamic> params) {
  final id = _nextId++;
  final c = Completer<dynamic>();
  _pending[id] = c;
  send({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params});
  return c.future;
}

void update(String sessionId, Map<String, dynamic> u) => send({
  'jsonrpc': '2.0',
  'method': 'session/update',
  'params': {'sessionId': sessionId, 'update': u},
});

Future<void> main() async {
  final needsAuth = Platform.environment['FAKE_NEEDS_AUTH'] == '1';
  var authed = false;
  Object? waitingTurn;

  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    final msg = jsonDecode(line) as Map<String, dynamic>;
    final id = msg['id'];
    final method = msg['method'];

    if (method == null) {
      _pending.remove(id)?.complete(msg['result'] ?? msg['error']);
      continue;
    }

    switch (method) {
      case 'initialize':
        send({
          'jsonrpc': '2.0',
          'id': id,
          'result': {
            'protocolVersion': 1,
            'agentInfo': {'name': 'fake', 'title': 'Fake Agent'},
            'agentCapabilities': {
              'loadSession': Platform.environment['FAKE_RESTORE'] == '1',
              'promptCapabilities': {'image': false},
            },
            'authMethods': [
              {'id': 'login', 'name': 'Log in', 'type': 'agent'},
            ],
          },
        });
      case 'authenticate':
        authed = true;
        send({'jsonrpc': '2.0', 'id': id, 'result': {}});
      case 'session/new':
        if (needsAuth && !authed) {
          send({
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32000, 'message': 'Authentication required'},
          });
          break;
        }
        send({
          'jsonrpc': '2.0',
          'id': id,
          'result': {
            'sessionId': 'sess-1',
            'modes': {
              'currentModeId': 'ask',
              'availableModes': [
                {'id': 'ask', 'name': 'Ask'},
                {'id': 'code', 'name': 'Code'},
              ],
            },
            'echoCwd': msg['params']['cwd'],
          },
        });
      case 'session/load':
        if (msg['params']['sessionId'] == 'previous') {
          send({
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'modes': {
                'currentModeId': 'code',
                'availableModes': [
                  {'id': 'code', 'name': 'Code'},
                ],
              },
            },
          });
        } else {
          send({
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32002, 'message': 'Unknown session'},
          });
        }
      case 'session/set_mode':
        send({'jsonrpc': '2.0', 'id': id, 'result': {}});
      case 'session/cancel':
        if (waitingTurn != null) {
          final sid = msg['params']['sessionId'] as String;
          update(sid, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': 'late cancelled text'},
          });
          await Future<void>.delayed(const Duration(milliseconds: 60));
          send({
            'jsonrpc': '2.0',
            'id': waitingTurn,
            'result': {'stopReason': 'cancelled'},
          });
          waitingTurn = null;
        }
      case 'session/prompt':
        if (Platform.environment['FAKE_WAITING_TURN'] == '1') {
          final sid = msg['params']['sessionId'] as String;
          waitingTurn = id;
          update(sid, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': 'Progress so far'},
          });
          update(sid, {
            'sessionUpdate': 'tool_call',
            'toolCallId': 'pending-tool',
            'title': 'Read note',
            'status': 'in_progress',
          });
          unawaited(
            request('session/request_permission', {
              'sessionId': sid,
              'toolCall': {'toolCallId': 'pending-tool'},
              'options': [
                {
                  'optionId': 'once',
                  'name': 'Allow once',
                  'kind': 'allow_once',
                },
              ],
            }),
          );
          if (Platform.environment['FAKE_CRASH'] == '1') {
            await Future<void>.delayed(const Duration(milliseconds: 150));
            exit(17);
          }
          break;
        }
        if (Platform.environment['FAKE_STOP_REASON'] case final reason?) {
          final params = msg['params'] as Map;
          update(params['sessionId'] as String, {
            'sessionUpdate': 'agent_message_chunk',
            'content': params['prompt'][0],
          });
          send({
            'jsonrpc': '2.0',
            'id': id,
            'result': {'stopReason': reason},
          });
          break;
        }
        unawaited(_runTurn(id, msg['params'] as Map<String, dynamic>));
    }
  }
}

Future<void> _runTurn(Object id, Map<String, dynamic> params) async {
  final sid = params['sessionId'] as String;
  final path = (params['prompt'] as List).first['text'] as String;

  update(sid, {
    'sessionUpdate': 'plan',
    'entries': [
      {'content': 'Read', 'status': 'in_progress', 'priority': 'high'},
      {'content': 'Write', 'status': 'pending', 'priority': 'high'},
    ],
  });

  final read =
      await request('fs/read_text_file', {'sessionId': sid, 'path': path})
          as Map;
  final content = read['content'] as String;

  update(sid, {
    'sessionUpdate': 'tool_call',
    'toolCallId': 't1',
    'title': 'Edit $path',
    'kind': 'edit',
    'status': 'pending',
  });

  final permission =
      await request('session/request_permission', {
            'sessionId': sid,
            'toolCall': {'toolCallId': 't1'},
            'options': [
              {'optionId': 'yes', 'name': 'Allow', 'kind': 'allow_once'},
              {'optionId': 'no', 'name': 'Reject', 'kind': 'reject_once'},
            ],
          })
          as Map;
  final outcome = permission['outcome'] as Map;
  final allowed =
      outcome['outcome'] == 'selected' && outcome['optionId'] == 'yes';

  if (allowed) {
    await request('fs/write_text_file', {
      'sessionId': sid,
      'path': path,
      'content': content.toUpperCase(),
    });
    update(sid, {
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 't1',
      'status': 'completed',
      'content': [
        {
          'type': 'diff',
          'path': path,
          'oldText': content,
          'newText': content.toUpperCase(),
        },
      ],
    });
  }

  final term =
      await request('terminal/create', {
            'sessionId': sid,
            'command': 'echo',
            'args': ['from-terminal'],
          })
          as Map;
  final terminalId = term['terminalId'];
  await request('terminal/wait_for_exit', {
    'sessionId': sid,
    'terminalId': terminalId,
  });
  final output =
      await request('terminal/output', {
            'sessionId': sid,
            'terminalId': terminalId,
          })
          as Map;
  await request('terminal/release', {
    'sessionId': sid,
    'terminalId': terminalId,
  });

  update(sid, {
    'sessionUpdate': 'agent_thought_chunk',
    'content': {'type': 'text', 'text': 'thinking'},
  });
  update(sid, {
    'sessionUpdate': 'agent_message_chunk',
    'content': {
      'type': 'text',
      'text':
          '${allowed ? 'wrote' : 'skipped'} ${(output['output'] as String).trim()}',
    },
  });
  send({
    'jsonrpc': '2.0',
    'id': id,
    'result': {'stopReason': allowed ? 'end_turn' : 'refusal'},
  });
}
