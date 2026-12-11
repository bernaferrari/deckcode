import 'dart:convert';
import 'dart:io';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/models/session.dart';
import 'package:deckcode/terminal/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

void main() {
  test('legacy sessions migrate once and survive a database restart', () async {
    final dir = await Directory.systemTemp.createTemp('deck-store');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/sessions.sqlite';
    final original = Session(
      id: 'one',
      name: 'one',
      title: 'Saved',
      history: [
        UserMessage(id: 'user', timestamp: DateTime(2026), text: 'hello'),
      ],
    );
    final raw = jsonEncode([
      original.toJson(),
      {'bad': true},
      {
        ...Session(id: 'two', name: 'two', title: 'Closed').toJson(),
        'closed': true,
      },
    ]);
    var store = SessionStore(sqlite3.open(path));
    store.importLegacy(raw, 'one');
    final state = store.load();
    expect(state.active, 'one');
    expect(state.closed.single.id, 'two');
    final updated = state.open.single.copyWith(draft: 'next');
    store.save([updated], [], 'one', {});
    store.close();
    store = SessionStore(sqlite3.open(path));
    addTearDown(store.close);
    store.importLegacy(raw, 'two');
    final restored = store.load();
    expect(restored.closed, isEmpty);
    expect(restored.active, 'one');
    expect(restored.open.single.draft, 'next');
    expect(restored.open.single.history.single.id, 'user');
  });
  test('edits write only changed messages and isolate damaged sessions', () {
    final db = sqlite3.openInMemory();
    final store = SessionStore(db);
    addTearDown(store.close);
    final a = Session(
      id: 'a',
      name: 'A',
      title: 'A',
      history: [
        UserMessage(id: 'user', timestamp: DateTime(2026), text: 'hello'),
      ],
    );
    final b = Session(id: 'b', name: 'B', title: 'B');
    store.save([a, b], [], 'a', {});
    db.execute(
      "CREATE TRIGGER no_rewrite BEFORE INSERT ON messages WHEN NEW.position=0 BEGIN SELECT RAISE(ABORT,'rewrote history'); END;",
    );
    store.save(
      [
        a.copyWith(
          history: [
            ...a.history,
            AgentMessage(
              id: 'answer',
              timestamp: DateTime(2026),
              text: 'yes',
              agentName: 'test',
            ),
          ],
        ),
        b,
      ],
      [],
      'a',
      {},
    );
    db.execute("UPDATE sessions SET metadata='broken' WHERE id='b'");
    expect(store.load().open.single.history, hasLength(2));
  });
}
