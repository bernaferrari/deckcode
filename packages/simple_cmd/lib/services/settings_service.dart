import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:codex_acp/codex_acp.dart';

class SettingsService {
  static const _fileName = 'settings.json';

  Future<Directory> get _termuxDir async {
    final dir = await getApplicationDocumentsDirectory();
    final termuxDir = Directory('${dir.path}/.termux');
    if (!await termuxDir.exists()) {
      await termuxDir.create(recursive: true);
    }
    return termuxDir;
  }

  Future<File> get _settingsFile async {
    final dir = await _termuxDir;
    return File('${dir.path}/$_fileName');
  }

  Future<List<AgentConfig>> loadAgents() async {
    try {
      final file = await _settingsFile;
      if (!await file.exists()) {
        // First run - return known agents with availability check
        return await _initializeKnownAgents();
      }

      final content = await file.readAsString();
      final Map<String, dynamic> json = jsonDecode(content);
      final List<dynamic> agentsJson = json['agents'] ?? [];

      return agentsJson
          .map((a) => AgentConfig.fromJson(a as Map<String, dynamic>))
          .toList();
    } catch (e) {
      print('Error loading settings: $e');
      return AgentConfig.knownAgents();
    }
  }

  Future<List<AgentConfig>> _initializeKnownAgents() async {
    final agents = <AgentConfig>[];

    for (final agent in AgentConfig.knownAgents()) {
      final isAvailable = await checkAgentAvailable(agent.command);
      agents.add(agent.copyWith(isEnabled: isAvailable));
    }

    // Save initial state
    await saveAgents(agents);
    return agents;
  }

  Future<bool> checkAgentAvailable(String command) async {
    try {
      final result = await Process.run('which', [command]);
      return result.exitCode == 0 && result.stdout.toString().trim().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveAgents(List<AgentConfig> agents) async {
    try {
      final file = await _settingsFile;
      final json = {'agents': agents.map((a) => a.toJson()).toList()};
      await file.writeAsString(jsonEncode(json));
    } catch (e) {
      print('Error saving settings: $e');
    }
  }

  Future<void> addAgent(AgentConfig agent) async {
    final agents = await loadAgents();
    agents.add(agent);
    await saveAgents(agents);
  }

  Future<void> updateAgent(AgentConfig agent) async {
    final agents = await loadAgents();
    final index = agents.indexWhere((a) => a.id == agent.id);
    if (index >= 0) {
      agents[index] = agent;
      await saveAgents(agents);
    }
  }

  Future<void> removeAgent(String id) async {
    final agents = await loadAgents();
    agents.removeWhere((a) => a.id == id);
    await saveAgents(agents);
  }
}
