import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/detail_cubit.dart';
import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:dev_cleaner/widgets/animation_helpers.dart';
import 'package:dev_cleaner/widgets/empty_state.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/app.dart';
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

      // Show empty state if no groups
      if (state.groups.isEmpty) {
        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          body: EmptyWorkflowState(
            onCreateWorkflow: () {
              // TODO: Show add workflow dialog
            },
          ),
        );
      }

      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: ListView(
          padding: EdgeInsets.all(DesignSystem.lg),
          children: [
            StaggeredListBuilder(
              itemCount: state.groups.length + 1,
              staggerDelay: const Duration(milliseconds: 80),
              itemBuilder: (context, index, animation) {
                // Show add group button at the end
                if (index == state.groups.length) {
                  return Padding(
                    padding: EdgeInsets.only(top: DesignSystem.md),
                    child: DottedBorder(
                      options: RoundedRectDottedBorderOptions(
                        radius: Radius.circular(defaultBorderRadius),
                        color: Theme.of(context).colorScheme.primary,
                        strokeCap: StrokeCap.round,
                        padding: EdgeInsets.zero,
                        dashPattern: [8, 8],
                      ),
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.primary,
                          padding: EdgeInsets.all(12),
                          elevation: 0,
                          backgroundColor: Colors.transparent,
                        ),
                        onPressed: () {
                          // TODO: Show add group dialog
                        },
                        child: Center(
                          child: Icon(
                            PhosphorIcons.plus(PhosphorIconsStyle.regular),
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final group = state.groups[index];
                return Padding(
                  padding: EdgeInsets.only(bottom: DesignSystem.md),
                  child: HoverEffect(
                    child: _buildGroupCard(context, group),
                  ),
                );
              },
            ),
          ],
        ),
      );
    });
  }

  Widget _buildGroupCard(BuildContext context, dynamic group) {
    return Container(
      padding: EdgeInsets.all(DesignSystem.lg),
      decoration: BoxDecoration(
        color: appColorsMap[group.items.first.color]![500]!
            .withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(DesignSystem.sm),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(DesignSystem.radiusSmall),
                  color: appColorsMap[group.items.first.color]![500]!,
                ),
                child: Icon(
                  PhosphorIcons.wine(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: DesignSystem.md),
              Expanded(
                child: Text(
                  group.name,
                  style: Theme.of(context).textTheme.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: DesignSystem.lg),
          // Actions in the group
          for (var item in group.items)
            Row(
              children: [
                TextButton(
                  onPressed: () {
                    context.read<ProcessCubit>().queueActions(item.actions);
                  },
                  child: Icon(
                    PhosphorIcons.playCircle(PhosphorIconsStyle.regular),
                    size: DesignSystem.iconSmall,
                    color: appColorsMap[group.items.first.color]![500]!,
                  ),
                ),
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      textStyle: Theme.of(context).textTheme.bodyMedium,
                      alignment: Alignment.centerLeft,
                      padding: EdgeInsets.symmetric(
                        horizontal: DesignSystem.md,
                        vertical: DesignSystem.sm,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () {
                      context.read<DetailCubit>().set(item);
                      Beamer.of(context).beamToNamed('/home/details');
                    },
                    child: Text(item.name),
                  ),
                ),
              ],
            ),
          SizedBox(height: DesignSystem.sm),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: appColorsMap[group.items.first.color]![500]!,
                  minimumSize: const Size.square(36),
                  padding: EdgeInsets.symmetric(horizontal: DesignSystem.md),
                  textStyle: Theme.of(context).textTheme.bodySmall,
                  side: BorderSide(
                    color: appColorsMap[group.items.first.color]![500]!,
                  ),
                ),
                onPressed: () {
                  // TODO: Show group folder
                },
                label: const Text("actions"),
                icon: Icon(
                  PhosphorIcons.folder(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                ),
              ),
              const Spacer(),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.square(36),
                  padding: EdgeInsets.zero,
                  side: BorderSide(
                    color: appColorsMap[group.items.first.color]![500]!,
                  ),
                ),
                onPressed: () {
                  // TODO: Show edit group dialog
                },
                child: Icon(
                  PhosphorIcons.pencil(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                  color: appColorsMap[group.items.first.color]![500]!,
                ),
              ),
              SizedBox(width: DesignSystem.sm),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.square(36),
                  backgroundColor: appColorsMap[group.items.first.color]![500]!,
                  padding: EdgeInsets.zero,
                ),
                onPressed: () {
                  // TODO: Show add action dialog
                },
                child: Icon(
                  PhosphorIcons.plus(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
