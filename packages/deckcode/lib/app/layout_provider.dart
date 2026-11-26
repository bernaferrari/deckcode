import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'layout_provider.g.dart';

@riverpod
class Layout extends _$Layout {
  static const _key = 'sidebar_compact';

  @override
  bool build() {
    Future.microtask(() async {
      final saved = (await SharedPreferences.getInstance()).getBool(_key);
      if (saved != null && ref.mounted) state = saved;
    });
    return true; // isCompact: collapsed until the saved choice loads
  }

  void toggleSidebar() => setCompact(!state);

  void setCompact(bool value) {
    state = value;
    SharedPreferences.getInstance().then((p) => p.setBool(_key, value));
  }
}
