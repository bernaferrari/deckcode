import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:simple_cmd/home/home_panel.dart';
import 'package:simple_cmd/details/details_screen.dart';
import 'package:simple_cmd/terminal/terminal_panel.dart';
import 'package:simple_cmd/settings/settings_screen.dart';
import 'package:simple_cmd/history/history_screen.dart';

import 'package:simple_cmd/usage/usage_screen.dart';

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
