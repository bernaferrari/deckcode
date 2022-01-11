import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/home/home_panel.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/app.dart';
import '../util.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool isTerminalShown = false;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeModel?>(builder: (context, state) {
      if (state == null) {
        return const SizedBox();
      }

      final colorScheme = getColorScheme(context, AppColorsEnum.stone);

      final containerColor = (colorScheme.brightness == Brightness.dark)
          ? colorScheme.secondaryContainer.withOpacity(0.07)
          : Color.alphaBlend(
              Colors.black.withOpacity(0.85), colorScheme.secondaryContainer);

      return Theme(
        data: getFlexThemeData(
          Theme.of(context).brightness,
          colorScheme: colorScheme,
          textTheme: Theme.of(context).textTheme,
        ),
        child: HomePanel(containerColor: containerColor),
      );
    });
  }
}
