import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/detail_cubit.dart';
import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/row_column_spacer.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/cubit/process_cubit.dart';

class HomePanel extends StatelessWidget {
  final Color containerColor;

  const HomePanel({
    required this.containerColor,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeModel?>(builder: (context, state) {
      if (state == null) {
        return const SizedBox();
      }

      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.background,
        // appBar: AppBar(
        //   title: Text(
        //     state.name,
        //     style: TextStyle(
        //       color: colorScheme.onBackground,
        //     ),
        //   ),
        //   backgroundColor: colorScheme.background,
        //   actions: [],
        //   elevation: 0,
        // ),
        floatingActionButton: FloatingActionButton(
          onPressed: () {},
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Icon(
            PhosphorIcons.plusBold,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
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
                    // color: containerColor,
                    color: appColorsMap[group.items.first.color]![500]!
                        .withOpacity(0.15),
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
                                color:
                                    appColorsMap[group.items.first.color]![500]!
                                // color: colorScheme.primaryContainer,
                                ),
                            child: Icon(
                              PhosphorIcons.wine,
                              size: 16,
                            ),
                          ),
                          SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              group.name,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 24),
                      for (var item in group.items)
                        Row(
                          children: [
                            TextButton(
                              onPressed: () {
                                print(
                                    "isRunning: ${context.read<ProcessCubit>().state.isRunning}");
                                // if (context
                                //         .read<ProcessCubit>()
                                //         .state
                                //         .isRunning ==
                                //     true) {
                                //   context.read<ProcessCubit>().stopRunning();
                                //   return;
                                // }

                                context
                                    .read<ProcessCubit>()
                                    .queueActions(item.actions);
                              },
                              child: Icon(
                                PhosphorIcons.playFill,
                                size: 16,
                                color: appColorsMap[group.items.first.color]![
                                    500]!,
                              ),
                            ),
                            Expanded(
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  textStyle:
                                      Theme.of(context).textTheme.bodyMedium,
                                  alignment: Alignment.centerLeft,
                                  primary: Theme.of(context)
                                      .colorScheme
                                      .onBackground,
                                  // backgroundColor:
                                  //     colorScheme.primaryContainer,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                                onPressed: () {
                                  context.read<DetailCubit>().set(item);
                                  Beamer.of(context)
                                      .beamToNamed('/home/details');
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
      );
    });
  }
}
