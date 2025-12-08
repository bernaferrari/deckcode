import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:codex_acp/codex_acp.dart';
import 'package:simple_cmd/services/settings_service.dart';
import 'package:uuid/uuid.dart';

part 'settings_provider.g.dart';

class SettingsState {
  final List<AgentConfig> agents;
  final bool isLoading;
  final int selectedColorIndex;
  final ThemeMode themeMode;

  const SettingsState({
    this.agents = const [],
    this.isLoading = true,
    this.selectedColorIndex = 0,
    this.themeMode = ThemeMode.system,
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
  }) {
    return SettingsState(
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
    state = state.copyWith(agents: agents, isLoading: false);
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
  }) async {
    final newAgent = AgentConfig(
      id: const Uuid().v4(),
      name: name,
      command: command,
      args: args,
      isKnown: false,
      isEnabled: true,
    );
    state = state.copyWith(agents: [...state.agents, newAgent]);
    await _service.addAgent(newAgent);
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
        final available = await _service.checkAgentAvailable(agent.command);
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
  }

  void setColorIndex(int index) {
    state = state.copyWith(selectedColorIndex: index);
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
  }
}
