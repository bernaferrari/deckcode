import 'package:test/test.dart';
import 'package:simple_cmd/terminal/logic/agent_message_parser.dart';
import 'package:simple_cmd/terminal/models/session.dart';
import 'package:simple_cmd/terminal/models/chat_message.dart';

void main() {
  late Session baseSession;

  setUp(() {
    baseSession = Session(
      id: 'test-session',
      name: 'Test Session',
      connectionState: ConnectionState.connected,
      activeAgentName: 'TestAgent',
    );
  });

  group('AgentMessageParser', () {
    group('agent_message_chunk', () {
      test('creates new AgentMessage for first chunk', () {
        final message = {
          'method': 'session/update',
          'params': {
            'sessionId': 'test-session',
            'update': {
              'sessionUpdate': 'agent_message_chunk',
              'content': {'type': 'text', 'text': 'Hello'},
            },
          },
        };

        final result = AgentMessageParser.process(baseSession, message);

        expect(result.history, hasLength(1));
        expect(result.history.first, isA<AgentMessage>());
        expect((result.history.first as AgentMessage).text, equals('Hello'));
        expect(
          (result.history.first as AgentMessage).agentName,
          equals('TestAgent'),
        );
      });

      test('appends to existing AgentMessage', () {
        final sessionWithMessage = baseSession.copyWith(
          history: [
            AgentMessage(
              id: 'msg-1',
              timestamp: DateTime.now(),
              text: 'Hello',
              agentName: 'TestAgent',
            ),
          ],
        );

        final message = {
          'method': 'session/update',
          'params': {
            'update': {
              'sessionUpdate': 'agent_message_chunk',
              'content': {'type': 'text', 'text': ' World'},
            },
          },
        };

        final result = AgentMessageParser.process(sessionWithMessage, message);

        expect(result.history, hasLength(1));
        expect(
          (result.history.first as AgentMessage).text,
          equals('Hello World'),
        );
      });

      test('preserves thinkingDuration when appending', () {
        final duration = Duration(seconds: 5);
        final sessionWithMessage = baseSession.copyWith(
          history: [
            AgentMessage(
              id: 'msg-1',
              timestamp: DateTime.now(),
              text: 'Hello',
              agentName: 'TestAgent',
              thinkingDuration: duration,
            ),
          ],
        );

        final message = {
          'method': 'session/update',
          'params': {
            'update': {
              'sessionUpdate': 'agent_message_chunk',
              'content': {'type': 'text', 'text': ' World'},
            },
          },
        };

        final result = AgentMessageParser.process(sessionWithMessage, message);
        final agentMsg = result.history.first as AgentMessage;

        expect(agentMsg.thinkingDuration, equals(duration));
      });
    });

    group('tool_call', () {
      test('creates ToolCallMessage', () {
        final message = {
          'method': 'session/update',
          'params': {
            'update': {
              'sessionUpdate': 'tool_call',
              'title': 'Read File',
              'toolCallId': 'call-123',
              'status': 'running',
            },
          },
        };

        final result = AgentMessageParser.process(baseSession, message);

        expect(result.history, hasLength(1));
        expect(result.history.first, isA<ToolCallMessage>());
        final toolMsg = result.history.first as ToolCallMessage;
        expect(toolMsg.toolName, equals('Read File'));
        expect(toolMsg.callId, equals('call-123'));
        expect(toolMsg.status, equals(ToolCallStatus.running));
      });
    });

    group('tool_call_update', () {
      test('updates existing ToolCallMessage', () {
        final sessionWithTool = baseSession.copyWith(
          history: [
            ToolCallMessage(
              id: 'msg-1',
              timestamp: DateTime.now(),
              toolName: 'Read File',
              callId: 'call-123',
              status: ToolCallStatus.running,
            ),
          ],
        );

        final message = {
          'method': 'session/update',
          'params': {
            'update': {
              'sessionUpdate': 'tool_call_update',
              'toolCallId': 'call-123',
              'status': 'completed',
              'output': 'File content here',
            },
          },
        };

        final result = AgentMessageParser.process(sessionWithTool, message);

        expect(result.history, hasLength(1));
        final toolMsg = result.history.first as ToolCallMessage;
        expect(toolMsg.status, equals(ToolCallStatus.completed));
        expect(toolMsg.output, equals('File content here'));
      });

      test('creates new message if callId not found', () {
        final message = {
          'method': 'session/update',
          'params': {
            'update': {
              'sessionUpdate': 'tool_call_update',
              'title': 'Unknown Tool',
              'toolCallId': 'unknown-call',
              'status': 'completed',
            },
          },
        };

        final result = AgentMessageParser.process(baseSession, message);

        expect(result.history, hasLength(1));
        expect(result.history.first, isA<ToolCallMessage>());
      });
    });

    group('agent_status', () {
      test('extracts workdir from status message', () {
        final message = {
          'method': 'session/update',
          'params': {
            'update': {
              'sessionUpdate': 'agent_status',
              'content': {'type': 'text', 'text': 'workdir: /path/to/project'},
            },
          },
        };

        final result = AgentMessageParser.process(baseSession, message);

        expect(result.workingDirectory, equals('/path/to/project'));
      });

      test('filters noise messages', () {
        final noiseMessages = [
          'model: gpt-4',
          'provider: openai',
          'approval: auto',
        ];

        for (final noise in noiseMessages) {
          final message = {
            'method': 'session/update',
            'params': {
              'update': {
                'sessionUpdate': 'agent_status',
                'content': {'type': 'text', 'text': noise},
              },
            },
          };

          final result = AgentMessageParser.process(baseSession, message);
          expect(result.history, isEmpty, reason: 'Should filter: $noise');
        }
      });
    });

    group('plan', () {
      test('creates PlanMessage from entries', () {
        final message = {
          'method': 'session/update',
          'params': {
            'update': {
              'sessionUpdate': 'plan',
              'entries': [
                {'content': 'Step 1: Analyze'},
                {'content': 'Step 2: Implement'},
                {'content': 'Step 3: Test'},
              ],
            },
          },
        };

        final result = AgentMessageParser.process(baseSession, message);

        expect(result.history, hasLength(1));
        expect(result.history.first, isA<PlanMessage>());
        final planMsg = result.history.first as PlanMessage;
        expect(planMsg.items, hasLength(3));
        expect(planMsg.items.first, equals('Step 1: Analyze'));
      });
    });

    group('unknown methods', () {
      test('ignores unknown session update types', () {
        final message = {
          'method': 'session/update',
          'params': {
            'update': {'sessionUpdate': 'unknown_type', 'data': 'some data'},
          },
        };

        final result = AgentMessageParser.process(baseSession, message);
        expect(result.history, isEmpty);
      });

      test('ignores non session/update methods', () {
        final message = {
          'method': 'other/method',
          'params': {'data': 'test'},
        };

        final result = AgentMessageParser.process(baseSession, message);
        expect(result.history, isEmpty);
      });
    });
  });
}
