import 'package:material_ui/material_ui.dart';
import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:acp_client/acp_client.dart';
import 'package:deckcode/services/settings_service.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'settings_provider.g.dart';

class SettingsState {
  final List<AgentConfig> agents;
  final bool isLoading;
  final int selectedColorIndex;
  final ThemeMode themeMode;

  /// The printed back on every deck.
  final CardBack cardBack;

  /// Whether each agent's command was found on this machine, by agent id.
  /// Missing until the check has run.
  final Map<String, bool> installed;
  final Map<String, String> missingCommands;

  const SettingsState({
    this.installed = const {},
    this.missingCommands = const {},
    this.cardBack = CardBack.lattice,
    this.agents = const [],
    this.isLoading = true,
    this.selectedColorIndex = 0,
    this.themeMode = ThemeMode.dark,
  });

  List<AgentConfig> get enabledAgents =>
      agents.where((a) => a.isEnabled).toList();
  List<AgentConfig> get knownAgents => agents.where((a) => a.isKnown).toList();
  List<AgentConfig> get customAgents =>
      agents.where((a) => !a.isKnown).toList();

  SettingsState copyWith({
    List<AgentConfig>? agents,
    bool? isLoading,
    int? selectedColorIndex,
    ThemeMode? themeMode,
    Map<String, bool>? installed,
    Map<String, String>? missingCommands,
    CardBack? cardBack,
  }) {
    return SettingsState(
      cardBack: cardBack ?? this.cardBack,
      installed: installed ?? this.installed,
      missingCommands: missingCommands ?? this.missingCommands,
      agents: agents ?? this.agents,
      isLoading: isLoading ?? this.isLoading,
      selectedColorIndex: selectedColorIndex ?? this.selectedColorIndex,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

@riverpod
class Settings extends _$Settings {
  final _service = SettingsService();

  @override
  SettingsState build() {
    _loadSettings();
    return const SettingsState();
  }

  Future<void> _loadSettings() async {
    final agents = await _service.loadAgents();

    final prefs = await SharedPreferences.getInstance();
    final colorIdx = prefs.getInt('settings_color_index') ?? 0;
    final backIdx = prefs.getInt('settings_card_back') ?? 0;
    final back = CardBack.values[backIdx.clamp(0, CardBack.values.length - 1)];
    CardBack.current.value = back;
    final themeIdx =
        prefs.getInt('settings_theme_mode') ?? 2; // 0=system, 1=light, 2=dark

    state = state.copyWith(
      agents: agents,
      isLoading: false,
      selectedColorIndex: colorIdx,
      cardBack: back,
      themeMode: ThemeMode.values[themeIdx.clamp(0, 2)],
    );
  }

  /// Looks up every agent's command, so Settings can say which are there.
  /// Run when Settings opens, not at launch: it may start a login shell.
  Future<void> checkInstalled() async {
    while (state.isLoading) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!ref.mounted) return;
    }
    final found = <String, bool>{};
    final missing = <String, String>{};
    for (final agent in state.agents) {
      final command = await _service.missingCommand(agent);
      found[agent.id] = command == null;
      if (command != null) missing[agent.id] = command;
    }
    if (!ref.mounted) return;
    state = state.copyWith(installed: found, missingCommands: missing);
  }

  Future<void> toggleAgent(String id, bool enabled) async {
    final index = state.agents.indexWhere((a) => a.id == id);
    if (index >= 0) {
      final updated = state.agents[index].copyWith(isEnabled: enabled);
      final newAgents = [...state.agents];
      newAgents[index] = updated;
      state = state.copyWith(agents: newAgents);
      await _service.updateAgent(updated);
    }
  }

  Future<void> addCustomAgent({
    required String name,
    required String command,
    List<String> args = const [],
    Map<String, String> env = const {},
    String description = '',
    String? registryId,
  }) async {
    final newAgent = AgentConfig(
      id: const Uuid().v4(),
      name: name,
      command: command,
      args: args,
      env: env,
      isKnown: false,
      isEnabled: true,
      description: description,
      registryId: registryId,
    );
    state = state.copyWith(agents: [...state.agents, newAgent]);
    await _service.addAgent(newAgent);
    await checkInstalled();
  }

  /// Adds an agent from the ACP Registry, downloading it first if needed.
  Future<void> addFromRegistry(
    AcpRegistryAgent entry, {
    void Function(String status)? onStatus,
  }) async {
    final launch =
        await entry.resolveLaunch() ?? await entry.install(onStatus: onStatus);
    final existing = state.agents
        .where((a) => a.registryId == entry.id)
        .firstOrNull;
    if (existing != null) {
      if (!existing.isEnabled) await toggleAgent(existing.id, true);
      return;
    }
    await addCustomAgent(
      name: entry.name,
      command: launch.command,
      args: launch.args,
      env: launch.env,
      description: entry.description,
      registryId: entry.id,
    );
  }

  Future<void> updateAgent(AgentConfig agent) async {
    final index = state.agents.indexWhere((a) => a.id == agent.id);
    if (index < 0) return;
    final agents = [...state.agents]..[index] = agent;
    state = state.copyWith(agents: agents);
    await _service.updateAgent(agent);
  }

  Future<void> removeAgent(String id) async {
    state = state.copyWith(
      agents: state.agents.where((a) => a.id != id).toList(),
    );
    await _service.removeAgent(id);
  }

  Future<void> refreshAvailability() async {
    final updatedAgents = <AgentConfig>[];
    for (final agent in state.agents) {
      if (agent.isKnown) {
        final available = await _service.isInstalled(agent);
        // Only update if it was disabled and now available
        if (!agent.isEnabled && available) {
          updatedAgents.add(agent.copyWith(isEnabled: true));
        } else {
          updatedAgents.add(agent);
        }
      } else {
        updatedAgents.add(agent);
      }
    }
    state = state.copyWith(agents: updatedAgents);
    await _service.saveAgents(updatedAgents);
    await checkInstalled();
  }

  void setColorIndex(int index) async {
    state = state.copyWith(selectedColorIndex: index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('settings_color_index', index);
  }

  void setCardBack(CardBack back) async {
    CardBack.current.value = back;
    state = state.copyWith(cardBack: back);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('settings_card_back', back.index);
  }

  void setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('settings_theme_mode', mode.index);
  }
}
