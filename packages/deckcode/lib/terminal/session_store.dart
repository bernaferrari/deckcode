import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3, Database;
import 'models/session.dart';

/// Tests and screenshot renders are isolated. The desktop entry point
/// supplies the persistent store before the first workspace opens.
final sessionStoreProvider = Provider<SessionStore>((ref) {
  final store = SessionStore(sqlite3.openInMemory());
  ref.onDispose(store.close);
  return store;
});

typedef _Record = ({Session session, bool closed, bool running, int position});

class SessionStore {
  final Database _db;
  Map<String, _Record> _saved = {};
  SessionStore(this._db) {
    _db.execute('''
      PRAGMA foreign_keys = ON;
      CREATE TABLE IF NOT EXISTS sessions(
        id TEXT PRIMARY KEY, position INTEGER, metadata TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS messages(
        session TEXT REFERENCES sessions(id) ON DELETE CASCADE,
        position INTEGER, body TEXT NOT NULL, PRIMARY KEY(session, position));
      CREATE TABLE IF NOT EXISTS workspace(id INTEGER PRIMARY KEY, active TEXT);
    ''');
  }

  void close() => _db.dispose();

  /// Import exactly once, even if the user later deletes every session.
  /// Leave the old preferences intact for recovery.
  void importLegacy(String? raw, String? active) {
    if (raw == null || _db.select('SELECT id FROM workspace').isNotEmpty) {
      return;
    }
    final open = <Session>[], closed = <Session>[];
    final List rows;
    try {
      rows = jsonDecode(raw) as List;
    } catch (error) {
      print('Cannot decode legacy session archive. Original retained: $error');
      return;
    }
    for (final row in rows) {
      try {
        final session = Session.fromJson(row as Map<String, dynamic>);
        (row['closed'] == true ? closed : open).add(session);
      } catch (error) {
        print('Skipped invalid legacy session: $error');
      }
    }
    save(open, closed, active ?? '', const {});
  }

  ({List<Session> open, List<Session> closed, String? active}) load() {
    final open = <Session>[], closed = <Session>[];
    final active =
        _db.select('SELECT active FROM workspace').firstOrNull?['active']
            as String?;
    _saved = {};
    for (final row in _db.select('SELECT * FROM sessions ORDER BY position')) {
      try {
        final data =
            jsonDecode(row['metadata'] as String) as Map<String, dynamic>;
        data['history'] = [
          for (final message in _db.select(
            'SELECT body FROM messages WHERE session=? ORDER BY position',
            [row['id']],
          ))
            jsonDecode(message['body'] as String),
        ];
        final session = Session.fromJson(data).copyWith(
          connectionState: ConnectionState.disconnected,
          clearStatus: true,
        );
        final archived = data['closed'] == true;
        (archived ? closed : open).add(session);
        // The recovered last turn differs from disk. Rewrite it on next save.
        final running = data['turnInProgress'] == true;
        _saved[session.id] = (
          session: running ? session.copyWith(history: const []) : session,
          closed: archived,
          running: running,
          position: row['position'] as int,
        );
      } catch (error) {
        // Keep damaged sessions on disk and load the rest independently.
        print('Failed to restore session ${row['id']}: $error');
      }
    }
    return (open: open, closed: closed, active: active);
  }

  void save(
    List<Session> open,
    List<Session> closed,
    String active,
    Set<String> running,
  ) {
    final next = <String, _Record>{};
    for (final archived in [false, true]) {
      for (final session in archived ? closed : open) {
        if (!session.hasConversation && !session.pending.hasSavedWork) continue;
        next[session.id] = (
          session: session,
          closed: archived,
          running: !archived && running.contains(session.id),
          position: next.length,
        );
      }
    }
    _db.execute('BEGIN IMMEDIATE');
    try {
      for (final id in _saved.keys.where((id) => !next.containsKey(id))) {
        _db.execute('DELETE FROM sessions WHERE id=?', [id]);
      }
      for (final entry in next.entries) {
        final record = entry.value;
        final old = _saved[entry.key];
        final session = record.session;
        if (identical(old?.session, session) &&
            old?.closed == record.closed &&
            old?.running == record.running &&
            old?.position == record.position) {
          continue;
        }
        final data = {
          ...session.toJson(includeHistory: false),
          if (record.closed) 'closed': true,
          if (record.running) 'turnInProgress': true,
        };
        _db.execute(
          'INSERT INTO sessions VALUES (?,?,?) ON CONFLICT(id) DO UPDATE SET position=excluded.position, metadata=excluded.metadata',
          [session.id, record.position, jsonEncode(data)],
        );
        final before = old?.session.history ?? const [];
        final history = session.history;
        if (identical(before, history)) continue;
        if (history.length < before.length) {
          _db.execute('DELETE FROM messages WHERE session=? AND position>=?', [
            session.id,
            history.length,
          ]);
        }
        for (final (i, message) in history.indexed) {
          if (i < before.length && identical(before[i], message)) continue;
          _db.execute('INSERT OR REPLACE INTO messages VALUES (?,?,?)', [
            session.id,
            i,
            jsonEncode(message.toJson()),
          ]);
        }
      }
      _db.execute('INSERT OR REPLACE INTO workspace VALUES (1,?)', [active]);
      _db.execute('COMMIT');
      _saved = next;
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }
}
