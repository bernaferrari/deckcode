import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/home/home_screen.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../app/app.dart';

class SuperiorHomeScreen extends StatefulWidget {
  const SuperiorHomeScreen({Key? key}) : super(key: key);

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<SuperiorHomeScreen> {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeModel?>(builder: (context, state) {
      if (state == null) {
        return const SizedBox();
      }

      final tailwindColor = AppColorsEnum.stone;

      final colorScheme = ColorScheme.fromSeed(
        seedColor: appColorsMap[tailwindColor]![500]!,
        brightness: Theme.of(context).brightness,
      ).copyWith(
        background: Color.alphaBlend(
            appColorsMap[AppColorsEnum.gray]![900]!.withOpacity(0.90),
            appColorsMap[tailwindColor]![900]!),
      );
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
        child: Scaffold(
          body: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    height: 32,
                    width: 32,
                    child: Icon(
                      PhosphorIcons.house,
                      size: 16,
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: colorScheme.background,
                      border: Border(
                        bottom: BorderSide(
                          color: colorScheme.onBackground.withOpacity(0.5),
                          width: 1,
                        ),
                      ),
                      // borderRadius: BorderRadius.circular(16)
                    ),
                    child: Row(
                      children: [
                        InkWell(
                          onHover: (hover) {},
                          onTap: () {},
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text("Tab1"),
                          ),
                        ),
                        InkWell(
                          onTap: () {},
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Icon(PhosphorIcons.x, size: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 16),
                  Icon(
                    PhosphorIcons.plus,
                    size: 16,
                  ),
                ],
              ),
              Expanded(child: HomeScreen()),
            ],
          ),
        ),
      );
    });
  }
}
