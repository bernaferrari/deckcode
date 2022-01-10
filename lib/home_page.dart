import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/detail_cubit.dart';
import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/row_column_spacer.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/app.dart';

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeModel?>(builder: (context, state) {
      if (state == null) {
        return const SizedBox();
      }

      final tailwindColor = AppColorsEnum.emerald;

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
        child: Row(
          children: [
            Expanded(
              child: Scaffold(
                backgroundColor: colorScheme.background,
                appBar: AppBar(
                  title: Text(
                    state.name,
                    style: TextStyle(
                      color: colorScheme.onBackground,
                    ),
                  ),
                  backgroundColor: colorScheme.background,
                  actions: [],
                  elevation: 0,
                ),
                floatingActionButton: FloatingActionButton(
                  onPressed: () {},
                  backgroundColor: colorScheme.primaryContainer,
                  child: Icon(
                    PhosphorIcons.plusBold,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                body: ListView(
                  padding: const EdgeInsets.all(24),
                  children: spaceColumn(
                    16,
                    [
                      for (var group in state.groups)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: containerColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        color: colorScheme.primaryContainer,
                                      ),
                                      child: Icon(
                                        PhosphorIcons.airplane,
                                        size: 16,
                                      )),
                                  SizedBox(width: 16),
                                  Expanded(
                                    child: Text(
                                      group.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 24),
                              for (var item in group.items)
                                Row(
                                  children: [
                                    TextButton(
                                      onPressed: () {},
                                      child: Icon(
                                        PhosphorIcons.playFill,
                                        size: 16,
                                      ),
                                    ),
                                    Expanded(
                                      child: TextButton(
                                        style: TextButton.styleFrom(
                                          textStyle: Theme.of(context)
                                              .textTheme
                                              .bodyMedium,
                                          alignment: Alignment.centerLeft,
                                          primary: colorScheme.onBackground,
                                          // backgroundColor:
                                          //     colorScheme.primaryContainer,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 8),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                        ),
                                        onPressed: () {
                                          context.read<DetailCubit>().set(item);
                                          Beamer.of(context)
                                              .beamToNamed('details');
                                        },
                                        child: Text(item.name),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}
