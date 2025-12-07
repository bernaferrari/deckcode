import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionStorage {
  static const String _paramApiKey = 'openrouter_api_key';
  static const String _paramModel = 'selected_model';

  // API Key & Preferences
  Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paramApiKey, key);
  }

  Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_paramApiKey);
  }

  Future<void> saveModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paramModel, model);
  }

  Future<String?> getModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_paramModel);
  }

  // JSONL History Persistence
  Future<File> _getHistoryFile() async {
    final directory = await getApplicationDocumentsDirectory();
    // Use a specific folder for our app
    final appDir = Directory('${directory.path}/.agentic_termux');
    if (!await appDir.exists()) {
      await appDir.create(recursive: true);
    }
    return File('${appDir.path}/session_history.jsonl');
  }

  Future<void> appendMessage(Map<String, dynamic> message) async {
    try {
      final file = await _getHistoryFile();
      // Append line
      await file.writeAsString(
        '${jsonEncode(message)}\n',
        mode: FileMode.append,
      );
    } catch (e) {
      print("Failed to save history: $e");
    }
  }

  Future<List<Map<String, dynamic>>> loadHistory() async {
    try {
      final file = await _getHistoryFile();
      if (!await file.exists()) return [];

      final lines = await file.readAsLines();
      return lines
          .where((line) => line.trim().isNotEmpty)
          .map((line) => jsonDecode(line) as Map<String, dynamic>)
          .toList();
    } catch (e) {
      print("Failed to load history: $e");
      return [];
    }
  }

  Future<void> clearHistory() async {
    try {
      final file = await _getHistoryFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      print("Failed to clear history: $e");
    }
  }
}
