import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:acp_client/acp_client.dart';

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

      final saved = agentsJson
          .map((a) => AgentConfig.fromJson(a as Map<String, dynamic>))
          .toList();
      return _withCurrentPresets(saved);
    } catch (_) {
      return AgentConfig.knownAgents();
    }
  }

  /// Known agents always use the current launch command; only the user's
  /// on/off choice is kept. New presets are added, retired ones dropped.
  List<AgentConfig> _withCurrentPresets(List<AgentConfig> saved) {
    final byId = {for (final a in saved) a.id: a};
    return [
      for (final preset in AgentConfig.knownAgents())
        preset.copyWith(isEnabled: byId[preset.id]?.isEnabled ?? false),
      ...saved.where((a) => !a.isKnown),
    ];
  }

  Future<List<AgentConfig>> _initializeKnownAgents() async {
    final agents = <AgentConfig>[];

    for (final agent in AgentConfig.knownAgents()) {
      final isAvailable = await isInstalled(agent);
      agents.add(agent.copyWith(isEnabled: isAvailable));
    }

    // Save initial state
    await saveAgents(agents);
    return agents;
  }

  /// The vendor CLI that signals a user actually uses an agent. Presets run
  /// through `npx`, which is present for everyone with Node.
  static const _signatureCommands = {
    'claude-code': 'claude',
    'codex': 'codex',
    'gemini-cli': 'gemini',
    'copilot': 'copilot',
    'qwen': 'qwen',
  };

  /// The command whose presence says an agent is installed.
  static String signatureCommand(AgentConfig agent) =>
      _signatureCommands[agent.id] ?? agent.command;

  Future<String?> missingCommand(AgentConfig agent) async {
    for (final command in {signatureCommand(agent), agent.command}) {
      if (!await checkAgentAvailable(command)) return command;
    }
    return null;
  }

  Future<bool> isInstalled(AgentConfig agent) async =>
      await missingCommand(agent) == null;

  Future<bool> checkAgentAvailable(String command) async {
    try {
      return await ShellEnvironment.which(command) != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveAgents(List<AgentConfig> agents) async {
    try {
      final file = await _settingsFile;
      final json = {'agents': agents.map((a) => a.toJson()).toList()};
      await file.writeAsString(jsonEncode(json));
    } catch (_) {
      // Ignore save errors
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
