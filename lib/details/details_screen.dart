import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/process_cubit.dart';
import 'package:dev_cleaner/util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/app.dart';
import '../app/cubit/detail_cubit.dart';
import '../data/item_model.dart';
import 'actions_panel.dart';

class DetailsScreen extends StatefulWidget {
  const DetailsScreen({Key? key}) : super(key: key);

  @override
  _DetailsScreenState createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DetailCubit, ItemModel?>(builder: (context, state) {
      if (state == null) {
        return const SizedBox();
      }

      final tailwindColor = state.color;
      final colorScheme = getColorScheme(context, tailwindColor);
      final containerColor = getContainerColor(colorScheme);

      return Theme(
        data: getFlexThemeData(
          Theme.of(context).brightness,
          colorScheme: colorScheme,
          textTheme: Theme.of(context).textTheme,
        ),
        child: Scaffold(
          backgroundColor: colorScheme.surface,
          appBar: AppBar(
            title: Text(
              state.name,
              style: TextStyle(
                color: colorScheme.onSurface,
              ),
            ),
            leading: BackButton(
              color: colorScheme.primary,
              onPressed: () {
                Beamer.of(context).popRoute();
              },
            ),
            backgroundColor: colorScheme.surface,
            actions: [],
            elevation: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(36),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.onSurface,
                  elevation: 0,
                  backgroundColor: colorScheme.onSurface.withValues(alpha: 0.07),
                  minimumSize: Size(32, 32),
                ),
                onPressed: () {},
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      PhosphorIcons.folder(PhosphorIconsStyle.bold),
                      color: colorScheme.onSurface,
                      size: 16,
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'codelessly/firebase',
                        style: Theme.of(context).textTheme.bodySmall!.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w400,
                              fontSize: 14,
                            ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton(
            // shape: RoundedRectangleBorder(
            //   borderRadius: BorderRadius.circular(16),
            // ),
            onPressed: () {
              if (context.read<ProcessCubit>().state.isRunning == true) {
                context.read<ProcessCubit>().stopRunning();
                return;
              }

              context.read<ProcessCubit>().queueActions(state.actions);
            },
            backgroundColor: colorScheme.primaryContainer,
            child: BlocBuilder<ProcessCubit, ProcessItem?>(
                builder: (context, state) {
              if (state?.isRunning == true) {
                return Icon(
                  PhosphorIcons.stop(PhosphorIconsStyle.fill),
                  color: colorScheme.onPrimaryContainer,
                );
              } else {
                return Icon(
                  PhosphorIcons.play(PhosphorIconsStyle.fill),
                  color: colorScheme.onPrimaryContainer,
                );
              }
            }),
          ),
          body: Center(
            child: ActionsPanel(
              colorScheme: colorScheme,
              containerColor: containerColor,
              state: state,
            ),
          ),
        ),
      );
    });
  }
}
