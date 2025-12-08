import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'layout_provider.g.dart';

@riverpod
class Layout extends _$Layout {
  @override
  bool build() {
    return true; // isCompact: true by default (collapsed sidebar)
  }

  void toggleSidebar() {
    state = !state;
  }

  void setCompact(bool value) {
    state = value;
  }
}
