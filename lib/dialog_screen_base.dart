import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Color getScaffoldDialogBackgroundColor(
    BuildContext context, AppColorsEnum colorName) {
  return Theme.of(context).brightness == Brightness.dark
      ? Color.alphaBlend(
          Colors.black.withValues(alpha: 0.40),
          appColorsMap[colorName]![900]!,
        )
      : Color.alphaBlend(
          Colors.white.withValues(alpha: 0.40),
          appColorsMap[colorName]![100]!,
        );
}

Color getScaffoldDialogBackgroundColorDarker(
    BuildContext context, AppColorsEnum colorName) {
  return Theme.of(context).brightness == Brightness.dark
      ? Color.alphaBlend(
          Colors.black.withValues(alpha: 0.75),
          appColorsMap[colorName]![900]!,
        )
      : Color.alphaBlend(
          Colors.white.withValues(alpha: 0.40),
          appColorsMap[colorName]![100]!,
        );
}

Color getPrimaryColor(BuildContext context, AppColorsEnum colorName) {
  return Theme.of(context).brightness == Brightness.dark
      ? appColorsMap[colorName]![200]!
      : appColorsMap[colorName]![800]!;
}

Color getPrimaryColorWeaker(BuildContext context, AppColorsEnum colorName) {
  return Theme.of(context).brightness == Brightness.dark
      ? appColorsMap[colorName]![300]!
      : appColorsMap[colorName]![700]!;
}

Color getBackgroundDialogColor(BuildContext context, AppColorsEnum colorName) {
  return Theme.of(context).brightness == Brightness.dark
      ? Color.alphaBlend(
          Colors.black.withValues(alpha: 0.60),
          appColorsMap[colorName]![900]!,
        )
      : appColorsMap[colorName]![100]!;
}

Color getSurfaceDialogColor(BuildContext context, AppColorsEnum colorName) {
  return Theme.of(context).brightness == Brightness.dark
      ? Color.alphaBlend(
          Colors.black.withValues(alpha: 0.20),
          appColorsMap[colorName]![900]!,
        )
      : appColorsMap[colorName]![100]!;
}

InputBorder getInputDecorationBorder(Color primaryColorWeaker) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: primaryColorWeaker),
    );

class DialogScreenBase extends StatelessWidget {
  final AppColorsEnum colorName;
  final List<Widget> children;
  final String appBarTitle;
  final List<Widget>? appBarActions;
  final Color? backgroundDialogColor;
  final double width;

  const DialogScreenBase({
    Key? key,
    required this.children,
    required this.colorName,
    required this.appBarTitle,
    this.width = 400,
    this.backgroundDialogColor,
    this.appBarActions,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: getScaffoldDialogBackgroundColor(context, colorName),
      body: SafeArea(
        top: true,
        bottom: true,
        child: Shortcuts(
          shortcuts: <LogicalKeySet, Intent>{
            LogicalKeySet(LogicalKeyboardKey.escape): const PopIntent(),
          },
          child: Actions(
            actions: <Type, Action<Intent>>{
              PopIntent: CallbackAction<PopIntent>(
                onInvoke: (_) => Navigator.of(context).pop(),
              ),
            },
            child: Center(
              child: SizedBox(
                width: width,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: backgroundDialogColor ??
                        (Theme.of(context).brightness == Brightness.dark
                            ? Color.alphaBlend(
                                Colors.black.withValues(alpha: 0.60),
                                appColorsMap[colorName]![900]!,
                              )
                            : appColorsMap[colorName]![100]!),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppBar(
                        foregroundColor:
                            Theme.of(context).colorScheme.onSurface,
                        title: Text(appBarTitle),
                        elevation: 0,
                        backgroundColor:
                            Theme.of(context).brightness == Brightness.dark
                                ? appColorsMap[colorName]![900]!
                                : appColorsMap[colorName]![200],
                        actions: appBarActions,
                      ),
                      Flexible(
                        child: ListView(
                          padding: const EdgeInsets.all(24),
                          shrinkWrap: true,
                          children: children,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PopIntent extends Intent {
  const PopIntent();
}
