import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'card_mode_provider.g.dart';

@riverpod
class CardMode extends _$CardMode {
  static const _key = 'card_mode';

  @override
  bool build() {
    Future.microtask(() async {
      final saved = (await SharedPreferences.getInstance()).getBool(_key);
      if (saved != null && ref.mounted) state = saved;
    });
    return true; // Deckcode Card Table is the primary workspace
  }

  void enable() => _set(true);

  void disable() => _set(false);

  void toggle() => _set(!state);

  void _set(bool value) {
    state = value;
    SharedPreferences.getInstance().then((p) => p.setBool(_key, value));
  }
}
