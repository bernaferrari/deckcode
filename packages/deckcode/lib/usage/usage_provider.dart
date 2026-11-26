import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'usage_model.dart';

class UsageNotifier extends Notifier<UsageStats> {
  static const _storageKey = 'usage_stats_v1';
  Timer? _saveDebouncer;

  @override
  UsageStats build() {
    _load();
    return UsageStats(lastUpdated: DateTime.now());
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_storageKey);
      if (jsonStr != null) {
        state = UsageStats.fromJson(jsonDecode(jsonStr));
      }
    } catch (e) {
      // Ignore errors, start fresh
    }
  }

  void _scheduleSave() {
    _saveDebouncer?.cancel();
    _saveDebouncer = Timer(const Duration(seconds: 2), () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_storageKey, jsonEncode(state.toJson()));
      } catch (e) {
        // Ignore save errors
      }
    });
  }

  void trackUserMessage(String text) {
    // Rough estimation: 4 chars per token
    final estimatedTokens = (text.length / 4).ceil();
    state = state.copyWith(
      totalUserMessages: state.totalUserMessages + 1,
      totalInputTokens: state.totalInputTokens + estimatedTokens,
      lastUpdated: DateTime.now(),
    );
    _scheduleSave();
  }

  void trackAgentMessage(String text) {
    final estimatedTokens = (text.length / 4).ceil();
    state = state.copyWith(
      totalAgentMessages: state.totalAgentMessages + 1,
      totalOutputTokens: state.totalOutputTokens + estimatedTokens,
      lastUpdated: DateTime.now(),
    );
    _scheduleSave();
  }

  void reset() {
    state = UsageStats(lastUpdated: DateTime.now());
    _scheduleSave();
  }
}

final usageProvider = NotifierProvider<UsageNotifier, UsageStats>(() {
  return UsageNotifier();
});
