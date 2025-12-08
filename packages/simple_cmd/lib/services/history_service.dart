import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class HistoryService {
  static const _fileName = 'sessions.json';

  Future<File> get _historyFile async {
    final dir = await getApplicationDocumentsDirectory();
    final termuxDir = Directory('${dir.path}/.termux');
    if (!await termuxDir.exists()) {
      await termuxDir.create(recursive: true);
    }
    return File('${termuxDir.path}/$_fileName');
  }

  Future<List<Map<String, dynamic>>> loadSessions() async {
    try {
      final file = await _historyFile;
      if (!await file.exists()) return [];

      final content = await file.readAsString();
      final List<dynamic> jsonList = jsonDecode(content);
      return jsonList.cast<Map<String, dynamic>>();
    } catch (e) {
      print('Error loading sessions: $e');
      return [];
    }
  }

  Future<void> saveSessions(List<Map<String, dynamic>> sessions) async {
    try {
      final file = await _historyFile;
      await file.writeAsString(jsonEncode(sessions));
    } catch (e) {
      print('Error saving sessions: $e');
    }
  }

  Future<void> addSession(Map<String, dynamic> session) async {
    final sessions = await loadSessions();
    // Keep only last 50 sessions
    if (sessions.length >= 50) {
      sessions.removeAt(0);
    }
    sessions.add(session);
    await saveSessions(sessions);
  }
}
