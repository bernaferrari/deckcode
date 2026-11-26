import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/terminal/terminal_provider.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(ProviderContainer, Terminal)> start() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(terminalProvider);
    await Future<void>.delayed(Duration.zero);
    return (container, container.read(terminalProvider.notifier));
  }

  test('new session over and over reuses one blank session', () async {
    final (container, terminal) = await start();
    await terminal.createSession('New session', workingDirectory: '/a');
    final first = container.read(terminalProvider).activeSessionId;
    await terminal.createSession('New session', workingDirectory: '/a');
    await terminal.createSession('New session', workingDirectory: '/a');
    final state = container.read(terminalProvider);
    expect(state.activeSessionId, first);
    expect(
      state.sessions.where((s) => s.isBlank && s.workingDirectory == '/a'),
      hasLength(1),
    );
  });

  test('a blank session in another folder is replaced, not kept', () async {
    final (container, terminal) = await start();
    await terminal.createSession('New session', workingDirectory: '/a');
    await terminal.createSession('New session', workingDirectory: '/b');
    final sessions = container.read(terminalProvider).sessions;
    expect(sessions.where((s) => s.workingDirectory == '/a'), isEmpty);
    expect(sessions.where((s) => s.workingDirectory == '/b'), hasLength(1));
  });

  test('a named session is kept; leaving a blank one drops it', () async {
    final (container, terminal) = await start();
    await terminal.createSession('New session', workingDirectory: '/a');
    final kept = container.read(terminalProvider).activeSessionId;
    terminal.renameSession(kept, 'Real work');

    await terminal.createSession('New session', workingDirectory: '/a');
    final blank = container.read(terminalProvider).activeSessionId;
    expect(blank, isNot(kept));

    terminal.switchSession(kept);
    final ids = container.read(terminalProvider).sessions.map((s) => s.id);
    expect(ids, contains(kept));
    expect(ids, isNot(contains(blank)));
  });
}
