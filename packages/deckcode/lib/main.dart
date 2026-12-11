import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';
import 'app/app.dart';
import 'terminal/session_store.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationSupportDirectory();
  final store = SessionStore(sqlite3.open('${dir.path}/sessions.sqlite'));
  final prefs = await SharedPreferences.getInstance();
  store.importLegacy(
    prefs.getString('sessions_v2'),
    prefs.getString('active_session_id'),
  );
  runApp(
    ProviderScope(
      overrides: [sessionStoreProvider.overrideWithValue(store)],
      child: const AppView(),
    ),
  );
}
