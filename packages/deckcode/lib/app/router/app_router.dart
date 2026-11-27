import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:deckcode/home/home_panel.dart';
import 'package:deckcode/details/details_screen.dart';
import 'package:deckcode/terminal/terminal_panel.dart';
import 'package:deckcode/settings/settings_screen.dart';
import 'package:deckcode/history/history_screen.dart';

import 'package:deckcode/usage/usage_screen.dart';

// Pre-generate part to allow compilation
part 'app_router.gr.dart';

@AutoRouterConfig()
class AppRouter extends RootStackRouter {
  @override
  List<AutoRoute> get routes => [
    AutoRoute(page: HomeRoute.page, path: '/home'),
    AutoRoute(page: TerminalRoute.page, path: '/terminal'),
    AutoRoute(page: DetailsRoute.page, path: '/details'),
    AutoRoute(page: HistoryRoute.page, path: '/history'),
    AutoRoute(page: SettingsRoute.page, path: '/settings'),
    AutoRoute(page: UsageRoute.page, path: '/usage'),
  ];
}
