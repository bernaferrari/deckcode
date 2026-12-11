import 'dart:async';
import 'dart:math';

import 'package:uuid/uuid.dart';
import 'acp_agent_client.dart';
import 'acp_config.dart';

/// Built-in simulated ACP agent so anyone can immediately experience
/// playing card combos, Jokers, live tool calls, and streaming output
/// with zero CLI or API key setup.
class DemoAgentAdapter implements AcpAgentClient, AcpConfigurable {
  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  final _random = Random();
  String? _sessionId;
  bool _cancelled = false;

  List<AcpConfigOption> _configOptions = const [
    AcpConfigOption(
      id: 'model',
      name: 'Model',
      category: 'model',
      currentValue: 'dealer-fast',
      values: [
        AcpConfigValue(
          value: 'dealer-fast',
          name: 'Dealer Fast',
          description: 'Quick hands, light reasoning',
        ),
        AcpConfigValue(
          value: 'dealer-deep',
          name: 'Dealer Deep',
          description: 'Slower, thinks every move through',
        ),
      ],
    ),
    AcpConfigOption(
      id: 'thought_level',
      name: 'Reasoning',
      category: 'thought_level',
      currentValue: 'medium',
      values: [
        AcpConfigValue(value: 'low', name: 'Low'),
        AcpConfigValue(value: 'medium', name: 'Medium'),
        AcpConfigValue(value: 'high', name: 'High'),
      ],
    ),
  ];

  @override
  List<AcpConfigOption> get configOptions => _configOptions;

  @override
  Future<void> setConfigOption(String id, String value) async {
    _configOptions = [
      for (final o in _configOptions) o.id == id ? o.withValue(value) : o,
    ];
  }

  @override
  Stream<Map<String, dynamic>> get onUpdate => _messageController.stream;

  @override
  String? get sessionId => _sessionId;

  @override
  Future<Map<String, dynamic>> initialize() async {
    _sessionId = const Uuid().v4();
    return {
      'protocolVersion': 1,
      'agentCapabilities': {'streaming': true, 'plans': true, 'tools': true},
      'agentInfo': {
        'name': 'demo',
        'title': 'Arcade Demo Agent',
        'version': '2026.1',
      },
    };
  }

  @override
  Future<String?> createSession({String? cwd}) async {
    return _sessionId;
  }

  @override
  Future<Map<String, dynamic>> prompt(
    String text, {
    List<Map<String, dynamic>>? images,
  }) async {
    _cancelled = false;
    final scenario = _pickScenario(text);
    final activeJokers = _extractJokers(text);

    // 1. Think out loud before acting
    final thought = text.endsWith(checkoutNote)
        ? scenario.planSteps.first
        : _thoughtFor(text, scenario, activeJokers);
    for (final word in thought.split(' ')) {
      if (_cancelled) return {'stopReason': 'cancelled'};
      _emitThoughtChunk('$word ');
      await _pause(28 + _random.nextInt(30));
    }
    await _pause(250);

    // 2. Emit the plan, then tick steps off as the tools run
    final steps = [
      for (final s in scenario.planSteps)
        s.replaceFirst(RegExp(r'^- \[[ x]\] '), ''),
    ];
    var done = 0;
    _emitPlan(steps, done);
    await _pause(300);
    if (_cancelled) return {'stopReason': 'cancelled'};

    for (final tool in scenario.tools) {
      if (_cancelled) return {'stopReason': 'cancelled'};
      final callId = const Uuid().v4();
      _emitToolCall(callId: callId, title: tool.title, status: 'running');
      await _pause(700 + _random.nextInt(500));
      if (_cancelled) return {'stopReason': 'cancelled'};
      _emitToolCallUpdate(
        callId: callId,
        title: tool.title,
        status: 'completed',
        output: tool.output,
      );
      _emitPlan(steps, ++done);
      await _pause(200);
    }
    _emitPlan(steps, steps.length);

    // 3. Build markdown response reflecting active Jokers
    final buffer = StringBuffer(scenario.responseMarkdown);
    if (activeJokers.isNotEmpty) {
      // A blank line first: `---` right under a paragraph would make that
      // paragraph a heading.
      buffer.writeln();
      buffer.writeln();
      buffer.writeln(
        '**House rules:** ${activeJokers.map((j) => '`$j`').join(' · ')}',
      );
    }

    // 4. Stream chunks smoothly
    final fullText = buffer.toString();
    final words = fullText.split(' ');
    for (int i = 0; i < words.length; i += 6) {
      if (_cancelled) return {'stopReason': 'cancelled'};
      final end = min(i + 6, words.length);
      final chunk =
          words.sublist(i, end).join(' ') + (end < words.length ? ' ' : '');
      _emitTextChunk(chunk);
      await _pause(14);
    }

    return {'stopReason': 'end_turn'};
  }

  List<String> _extractJokers(String prompt) {
    final match = RegExp(
      r'\[(?:JOKERS|HOUSE RULES):\s*([^\]]+)\]',
    ).firstMatch(prompt);
    if (match == null) return const [];
    return match
        .group(1)!
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  // Keep the onboarding hand independent of the current folder and house rules.
  static const checkoutNote = r'Checkout demo · Free delivery starts at $50.';
  _DemoScenario _pickScenario(String prompt) {
    if (prompt.endsWith(checkoutNote)) {
      if (prompt.contains('Write focused unit tests')) {
        return const _DemoScenario(
          planSteps: [
            'Check both sides of the threshold',
            'Run checkout tests',
          ],
          tools: [
            _DemoTool(
              title: 'edit · test/checkout_test.dart',
              output:
                  'expect(delivery(4999), 500);\nexpect(delivery(5000), 0);\nexpect(delivery(5001), 0);',
            ),
            _DemoTool(
              title: 'run_command · dart test test/checkout_test.dart',
              output: '+3: All tests passed!',
            ),
          ],
          responseMarkdown: r'''**3 checks passed** in the sample checkout.

| Cart | Delivery |
|---|---|
| $49.99 | $5.00 |
| $50.00 | Free |
| $50.01 | Free |

The new boundary test catches the original bug.''',
        );
      }
      return const _DemoScenario(
        planSteps: [
          'Read the checkout diff',
          'Restore free delivery at the threshold',
        ],
        tools: [
          _DemoTool(
            title: 'run_command · git diff lib/checkout.dart',
            output:
                '- return cents >= 5000 ? 0 : 500;\n+ return cents > 5000 ? 0 : 500;',
          ),
          _DemoTool(
            title: 'edit · lib/checkout.dart',
            output: 'Restored the inclusive comparison.',
          ),
        ],
        responseMarkdown:
            r'''A cart worth **exactly $50** was charged $5 for delivery. The comparison excluded the threshold.

```diff
- return cents > 5000 ? 0 : 500;
+ return cents >= 5000 ? 0 : 500;
```''',
      );
    }

    final lower = prompt.toLowerCase();
    // A step's prompt comes last, after any attached context and house
    // rules, so its own words decide. Kinds are tried most specific first:
    // "review the code for subtle bugs" is a bug hunt, not a review.
    // (Checking the whole prompt in a fixed order answered "tests" to every
    // hand whose diff or rules mentioned tests anywhere.)
    const kinds = {
      'security': ['security', 'vulnerab'],
      'bug': ['bug', 'fix', 'debug', 'leak'],
      'refactor': ['refactor', 'optim', 'perf', 'coupled'],
      'test': ['test', 'regression'],
      'review': ['review', 'audit', 'critique'],
    };
    String? kindOf(String text) {
      for (final MapEntry(:key, :value) in kinds.entries) {
        if (value.any(text.contains)) return key;
      }
      return null;
    }

    // Attached context (a diff, files) is appended after "Context:"; it
    // says nothing about what was asked, so it is cut off first.
    final cut = lower.indexOf('\n\ncontext:\n');
    final ask = (cut == -1 ? lower : lower.substring(0, cut))
        .trim()
        .split('\n\n')
        .last;
    // The verification card mentions fixing failures. It checks the patch
    // already made instead of replaying the patch scenario.
    if (ask.startsWith('verify the latest changes')) {
      return const _DemoScenario(
        planSteps: [
          '- [x] Replay a streamed response',
          '- [x] Check the sample project',
        ],
        tools: [
          _DemoTool(
            title: 'run_command · flutter test test/streaming_test.dart',
            output: '1 test passed. Each chunk updated the visible text.',
          ),
          _DemoTool(
            title: 'run_command · dart analyze',
            output: 'No issues found.',
          ),
        ],
        responseMarkdown:
            '**Both sample checks passed.** The message updated after each chunk and the analyzer found no issues.',
      );
    }
    var kind = ask.startsWith('after reviewing the diff,')
        ? 'review'
        : kindOf(ask);
    // Looking for bugs is not fixing them: a hunt reports what it found and
    // leaves the patch to the step that asks for one.
    if (kind == 'bug' &&
        !ask.contains('fix') &&
        (ask.contains('subtle bugs') ||
            ask.contains('race') ||
            ask.contains('hunt'))) {
      kind = 'hunt';
    }

    if (kind == 'hunt') {
      return const _DemoScenario(
        planSteps: [
          '- [x] Read the changed files around session state',
          '- [x] Trace how streaming updates reach listeners',
          '- [x] Rank what could break, worst first',
        ],
        tools: [
          _DemoTool(
            title: 'run_command · git diff --stat',
            output: ' 3 files changed, 64 insertions(+), 18 deletions(-)',
          ),
          _DemoTool(
            title: 'read_file · lib/terminal/models/session.dart',
            output: 'Read 212 lines · props compare history.length',
          ),
        ],
        responseMarkdown: '''### Two Bugs Found

1. **Missed streaming updates.** `Session.props` compares `history.length`, so a reply that grows in place looks unchanged and `select()` listeners never rebuild.
2. **Stale status line.** `statusMessage` is not in `props` either, so "Thinking…" can stick after a turn ends.

Nothing is patched yet. Both live in `session.dart`; a fix is a one-line change to `props`.''',
      );
    }

    if (kind == 'test') {
      return const _DemoScenario(
        planSteps: [
          '- [x] Locate changed modules and untested branches',
          '- [x] Write isolated unit & widget test cases',
          '- [x] Execute test suite and verify assertions',
        ],
        tools: [
          _DemoTool(
            title: 'read_file · lib/card_mode/table_provider.dart',
            output: 'Read 184 lines · identified 3 state transitions',
          ),
          _DemoTool(
            title: 'run_command · flutter test test/card_combo_test.dart',
            output: '00:01 +7: All tests passed!\nExit code: 0',
          ),
        ],
        responseMarkdown: '''### Regression Tests Added

Wrote **7 focused test cases** covering combo detection, house rule stacking, and sequential hand execution:

```dart
test('Context + Code + Verify makes a Safe Ship ×3', () {
  final combo = ComboDetector.evaluate(
    [gitDiffCard, patchBugCard, addTestsCard],
    const [],
  );
  expect(combo.name, 'Safe Ship');
  expect(combo.baseMultiplier, 3.0);
});
```

All assertions pass cleanly (`Exit code: 0`, 0 skipped).''',
      );
    }

    if (kind == 'security') {
      return const _DemoScenario(
        planSteps: [
          '- [x] Scan command execution & file I/O boundaries',
          '- [x] Check path traversal and secret exposure guards',
          '- [x] Report severity-ranked findings with patches',
        ],
        tools: [
          _DemoTool(
            title: 'grep_search · Process.run|File\\(',
            output: 'Scanned 24 Dart files · 4 shell boundaries inspected',
          ),
          _DemoTool(
            title: 'dart analyze --fatal-warnings',
            output: 'Analyzing deckcode... No issues found!',
          ),
        ],
        responseMarkdown: '''### Security Audit Complete

- **High:** Avoid passing unescaped user paths directly into `sh -c` when invoking `git` subcommands — pass argument lists directly to `Process.run('git', [...])`.
- **Medium:** Sensitive file filter in context injection currently matches `.env` and `.pem`; consider adding `*.keystore` and `service-account*.json`.
- **Pass:** No hardcoded API tokens or credentials detected in workspace.''',
      );
    }

    if (kind == 'bug') {
      return const _DemoScenario(
        planSteps: [
          '- [x] Inspect recent git diff and state equality',
          '- [x] Reproduce edge case in session streaming updates',
          '- [x] Update the session equality check',
        ],
        tools: [
          _DemoTool(
            title: 'run_command · git diff --stat',
            output: ' 3 files changed, 64 insertions(+), 18 deletions(-)',
          ),
          _DemoTool(
            title: 'edit_file · lib/terminal/models/session.dart',
            output:
                'Patched Equatable props to track live streaming updates (+2/-1)',
          ),
        ],
        responseMarkdown: '''### Bug Isolated & Patched

Found a subtle state-equality bug where in-place token streaming kept `history.length` unchanged, causing `select()` listeners to miss incremental updates.

```diff
- List<Object?> get props => [id, name, connectionState, history.length];
+ List<Object?> get props => [id, name, connectionState, history, statusMessage];
```

The sample patch is ready. Replay a streamed response to check that each chunk appears.''',
      );
    }

    if (kind == 'review') {
      return const _DemoScenario(
        planSteps: [
          '- [x] Read uncommitted git diff across workspace',
          '- [x] Evaluate architecture, error handling, and UX states',
          '- [x] Synthesize actionable staff-level review notes',
        ],
        tools: [
          _DemoTool(
            title: 'run_command · git status --short',
            output:
                'M packages/deckcode/lib/card_mode/playing_card.dart\nM packages/deckcode/lib/card_mode/card_mode_screen.dart',
          ),
          _DemoTool(
            title: 'dart analyze',
            output: 'Analyzing deckcode... No issues found!',
          ),
        ],
        responseMarkdown: '''### Sample review

Review completed: the new selection order looks correct. One boundary case needs a test.

In `card_mode_screen.dart`, try selecting a fifth card while all four slots are full. Check that the original selection stays intact.''',
      );
    }

    if (kind == 'refactor') {
      return const _DemoScenario(
        planSteps: [
          '- [x] Profile widget rebuilds and painter allocations',
          '- [x] Isolate hot CustomPainter layers with RepaintBoundary',
          '- [x] Confirm frame times stay under 8ms at 120Hz',
        ],
        tools: [
          _DemoTool(
            title: 'read_file · lib/card_mode/playing_card.dart',
            output: 'Analyzed animation controllers and paint complexity',
          ),
          _DemoTool(
            title: 'edit_file · lib/card_mode/playing_card.dart',
            output:
                'Wrapped specular sheen painter in RepaintBoundary (+14/-9)',
          ),
        ],
        responseMarkdown: '''### Performance Refactor Applied

- Wrapped individual 3D card faces in `RepaintBoundary` so hover tilt on one card never repaints sibling cards in the fan.
- Replaced per-frame `LinearGradient` allocations during idle state with conditional foil painting only when hovered, selected, or marked foil.
- Estimated idle GPU cost reduced by **~65%** while keeping 120fps hover tilt silky smooth.''',
      );
    }

    return const _DemoScenario(
      planSteps: [
        '- [x] Gather workspace context and active constraints',
        '- [x] Synthesize focused implementation plan',
        '- [x] Verify outputs against project conventions',
      ],
      tools: [
        _DemoTool(
          title: 'list_files · packages/deckcode/lib',
          output: '42 Dart files indexed · Riverpod + AutoRoute + ACP detected',
        ),
        _DemoTool(
          title: 'dart analyze',
          output: 'Analyzing deckcode... No issues found!',
        ),
      ],
      responseMarkdown: '''### Action Executed

Completed your card against the current workspace context.

- **Context inspected:** workspace structure, active session state, and recent changes.
- **Result:** Clean pass with zero warnings. Ready for your next card or follow-up combo!''',
    );
  }

  String _thoughtFor(
    String prompt,
    _DemoScenario scenario,
    List<String> jokers,
  ) {
    final ask = prompt
        .split('\n')
        .map((l) => l.trim())
        // Skip the house-rules block ("[HOUSE RULES: …]", its intro line
        // and its "- Rule: …" items) to find what was actually asked.
        .firstWhere(
          (l) =>
              l.isNotEmpty &&
              !l.startsWith('[') &&
              !l.startsWith('- ') &&
              l != 'Follow these throughout:' &&
              l != 'Active constraints:',
          orElse: () => 'the request',
        );
    final short = ask.length > 70 ? '${ask.substring(0, 70)}…' : ask;
    final rules = jokers.isEmpty
        ? ''
        : ' The standing rules are ${jokers.join(' and ')}, so I should keep that in mind before editing anything.';
    final first = scenario.tools.first.title.split(' · ').last;
    return 'The ask is "$short". Before changing code I want to see what is '
        'actually there, so I will start with $first.$rules I will '
        'check my work with a quick verification pass at the end.';
  }

  void _emitThoughtChunk(String text) {
    _messageController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'agent_thought_chunk',
          'content': {'type': 'text', 'text': text},
        },
      },
    });
  }

  void _emitPlan(List<String> steps, int done) {
    _messageController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'plan',
          'entries': [
            for (final (i, s) in steps.indexed)
              {
                'content': s,
                'status': i < done
                    ? 'completed'
                    : (i == done ? 'in_progress' : 'pending'),
              },
          ],
        },
      },
    });
  }

  void _emitToolCall({
    required String callId,
    required String title,
    required String status,
  }) {
    _messageController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'tool_call',
          'toolCallId': callId,
          'title': title,
          'status': status,
        },
      },
    });
  }

  void _emitToolCallUpdate({
    required String callId,
    required String title,
    required String status,
    required String output,
  }) {
    _messageController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'tool_call_update',
          'toolCallId': callId,
          'title': title,
          'status': status,
          'output': output,
        },
      },
    });
  }

  void _emitTextChunk(String text) {
    _messageController.add({
      'method': 'session/update',
      'params': {
        'sessionId': _sessionId,
        'update': {
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': text},
        },
      },
    });
  }

  Future<void> _pause(int ms) => Future.delayed(Duration(milliseconds: ms));

  @override
  Future<void> cancel() async {
    _cancelled = true;
  }

  @override
  Future<void> close() async {
    _cancelled = true;
    await _messageController.close();
  }

  @override
  Future<dynamic> sendRequest(String method, [dynamic params]) async => null;

  @override
  Future<void> sendNotification(String method, [dynamic params]) async {}
}

class _DemoScenario {
  final List<String> planSteps;
  final List<_DemoTool> tools;
  final String responseMarkdown;

  const _DemoScenario({
    required this.planSteps,
    required this.tools,
    required this.responseMarkdown,
  });
}

class _DemoTool {
  final String title;
  final String output;

  const _DemoTool({required this.title, required this.output});
}
