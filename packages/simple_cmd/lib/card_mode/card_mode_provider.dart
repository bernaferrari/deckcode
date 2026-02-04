import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'card_mode_provider.g.dart';

@riverpod
class CardMode extends _$CardMode {
  @override
  bool build() {
    return false; // Card mode is off by default
  }

  void enable() {
    state = true;
  }

  void disable() {
    state = false;
  }

  void toggle() {
    state = !state;
  }
}
