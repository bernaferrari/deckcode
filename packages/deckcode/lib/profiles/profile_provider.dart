import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'profile_model.dart';

class ProfileState {
  final List<AgentProfile> profiles;
  final String? activeProfileId;

  const ProfileState({this.profiles = const [], this.activeProfileId});

  ProfileState copyWith({
    List<AgentProfile>? profiles,
    String? activeProfileId,
    bool clearActiveProfile = false,
  }) {
    return ProfileState(
      profiles: profiles ?? this.profiles,
      activeProfileId: clearActiveProfile
          ? null
          : (activeProfileId ?? this.activeProfileId),
    );
  }

  AgentProfile? get activeProfile {
    if (activeProfileId == null) return null;
    try {
      return profiles.firstWhere((p) => p.id == activeProfileId);
    } catch (_) {
      return null;
    }
  }
}

class ProfileNotifier extends Notifier<ProfileState> {
  static const _storageKey = 'agent_profiles_v1';
  static const _activeKey = 'active_profile_id';

  late final Future<void> ready;
  @override
  ProfileState build() {
    ready = _load();
    ref.onDispose(() => _saveDebouncer?.cancel());
    return ProfileState(profiles: defaultProfiles.toList());
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_storageKey);
      final activeId = prefs.getString(_activeKey);

      List<AgentProfile> profiles = [...defaultProfiles];

      if (jsonStr != null) {
        final List<dynamic> decoded = jsonDecode(jsonStr);
        final customProfiles = decoded
            .map((e) => AgentProfile.fromJson(e as Map<String, dynamic>))
            .toList();

        // Merge: keep defaults, add custom
        final customIds = customProfiles.map((p) => p.id).toSet();
        profiles = [
          ...profiles.where((p) => !customIds.contains(p.id)),
          ...customProfiles,
        ];
      }

      if (!ref.mounted) return;
      state = ProfileState(profiles: profiles, activeProfileId: activeId);
    } catch (e) {
      // The initial state already contains the built-in profiles.
    }
  }

  Timer? _saveDebouncer;

  void _scheduleSave() {
    _saveDebouncer?.cancel();
    _saveDebouncer = Timer(const Duration(seconds: 1), () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        // Only save non-default profiles
        final custom = state.profiles
            .where((p) => !defaultProfiles.contains(p))
            .toList();
        await prefs.setString(
          _storageKey,
          jsonEncode(custom.map((p) => p.toJson()).toList()),
        );
        if (state.activeProfileId != null) {
          await prefs.setString(_activeKey, state.activeProfileId!);
        } else {
          await prefs.remove(_activeKey);
        }
      } catch (_) {
        // Ignore save errors
      }
    });
  }

  void setActive(String? profileId) {
    state = state.copyWith(
      activeProfileId: profileId,
      clearActiveProfile: profileId == null,
    );
    _scheduleSave();
  }

  void addProfile(String name, String systemPrompt, {String? iconName}) {
    final profile = AgentProfile(
      id: const Uuid().v4(),
      name: name,
      systemPrompt: systemPrompt,
      iconName: iconName,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(profiles: [...state.profiles, profile]);
    _scheduleSave();
  }

  void updateProfile(
    String id, {
    String? name,
    String? systemPrompt,
    String? iconName,
  }) {
    state = state.copyWith(
      profiles: state.profiles.map((p) {
        if (p.id == id) {
          return p.copyWith(
            name: name,
            systemPrompt: systemPrompt,
            iconName: iconName,
          );
        }
        return p;
      }).toList(),
    );
    _scheduleSave();
  }

  void deleteProfile(String id) {
    // Don't allow deleting default profiles
    if (defaultProfiles.any((p) => p.id == id)) return;

    state = state.copyWith(
      profiles: state.profiles.where((p) => p.id != id).toList(),
      activeProfileId: state.activeProfileId == id
          ? null
          : state.activeProfileId,
      clearActiveProfile: state.activeProfileId == id,
    );
    _scheduleSave();
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, ProfileState>(() {
  return ProfileNotifier();
});
