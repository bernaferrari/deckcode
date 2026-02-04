// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AutoRouterGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

part of 'app_router.dart';

/// generated route for
/// [DetailsScreen]
class DetailsRoute extends PageRouteInfo<void> {
  const DetailsRoute({List<PageRouteInfo>? children})
    : super(DetailsRoute.name, initialChildren: children);

  static const String name = 'DetailsRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const DetailsScreen();
    },
  );
}

/// generated route for
/// [HistoryScreen]
class HistoryRoute extends PageRouteInfo<void> {
  const HistoryRoute({List<PageRouteInfo>? children})
    : super(HistoryRoute.name, initialChildren: children);

  static const String name = 'HistoryRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const HistoryScreen();
    },
  );
}

/// generated route for
/// [HomePanel]
class HomeRoute extends PageRouteInfo<HomeRouteArgs> {
  HomeRoute({
    Key? key,
    required Color containerColor,
    List<PageRouteInfo>? children,
  }) : super(
         HomeRoute.name,
         args: HomeRouteArgs(key: key, containerColor: containerColor),
         initialChildren: children,
       );

  static const String name = 'HomeRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<HomeRouteArgs>();
      return HomePanel(key: args.key, containerColor: args.containerColor);
    },
  );
}

class HomeRouteArgs {
  const HomeRouteArgs({this.key, required this.containerColor});

  final Key? key;

  final Color containerColor;

  @override
  String toString() {
    return 'HomeRouteArgs{key: $key, containerColor: $containerColor}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HomeRouteArgs) return false;
    return key == other.key && containerColor == other.containerColor;
  }

  @override
  int get hashCode => key.hashCode ^ containerColor.hashCode;
}

/// generated route for
/// [SettingsScreen]
class SettingsRoute extends PageRouteInfo<void> {
  const SettingsRoute({List<PageRouteInfo>? children})
    : super(SettingsRoute.name, initialChildren: children);

  static const String name = 'SettingsRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const SettingsScreen();
    },
  );
}

/// generated route for
/// [TerminalPanel]
class TerminalRoute extends PageRouteInfo<TerminalRouteArgs> {
  TerminalRoute({
    Key? key,
    required Color containerColor,
    List<PageRouteInfo>? children,
  }) : super(
         TerminalRoute.name,
         args: TerminalRouteArgs(key: key, containerColor: containerColor),
         initialChildren: children,
       );

  static const String name = 'TerminalRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<TerminalRouteArgs>();
      return TerminalPanel(key: args.key, containerColor: args.containerColor);
    },
  );
}

class TerminalRouteArgs {
  const TerminalRouteArgs({this.key, required this.containerColor});

  final Key? key;

  final Color containerColor;

  @override
  String toString() {
    return 'TerminalRouteArgs{key: $key, containerColor: $containerColor}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! TerminalRouteArgs) return false;
    return key == other.key && containerColor == other.containerColor;
  }

  @override
  int get hashCode => key.hashCode ^ containerColor.hashCode;
}

/// generated route for
/// [UsageScreen]
class UsageRoute extends PageRouteInfo<void> {
  const UsageRoute({List<PageRouteInfo>? children})
    : super(UsageRoute.name, initialChildren: children);

  static const String name = 'UsageRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const UsageScreen();
    },
  );
}
