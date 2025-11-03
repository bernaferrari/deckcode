import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/detail_cubit.dart';
import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/home/templates_browser.dart';
import 'package:dev_cleaner/services/makefile_import_service.dart';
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
          body: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  EmptyWorkflowState(
                    onCreateWorkflow: () {
                      // TODO: Show add workflow dialog
                    },
                  ),
                  SizedBox(height: DesignSystem.xl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildImportButton(context),
                      SizedBox(width: DesignSystem.md),
                      _buildTemplatesButton(context),
                    ],
                  ),
                ],
              ),
            ),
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

  /// Build the import Makefile button
  Widget _buildImportButton(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => _handleMakefileImport(context),
      icon: Icon(PhosphorIcons.upload(PhosphorIconsStyle.regular)),
      label: Text('Import Makefile'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        padding: EdgeInsets.symmetric(
          horizontal: DesignSystem.lg,
          vertical: DesignSystem.md,
        ),
      ),
    );
  }

  /// Build the browse templates button
  Widget _buildTemplatesButton(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () {
        showDialog(
          context: context,
          builder: (context) => const TemplatesBrowserDialog(),
        );
      },
      icon: Icon(PhosphorIcons.package(PhosphorIconsStyle.regular)),
      label: const Text('Browse Templates'),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: DesignSystem.lg,
          vertical: DesignSystem.md,
        ),
      ),
    );
  }

  /// Handle Makefile import with file picker and confirmation
  void _handleMakefileImport(BuildContext context) async {
    try {
      // Show loading dialog
      if (!context.mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );

      // Quick import (file picker + parse)
      final result = await MakefileImportService.quickImport();

      // Close loading dialog
      if (!context.mounted) return;
      Navigator.pop(context);

      if (!result.success) {
        // Show error
        if (!context.mounted) return;
        _showImportErrorDialog(context, result.errorMessage ?? 'Unknown error');
        return;
      }

      // Show confirmation dialog
      if (!context.mounted) return;
      _showImportConfirmationDialog(context, result);
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      _showImportErrorDialog(context, 'Unexpected error: $e');
    }
  }

  /// Show import confirmation dialog
  void _showImportConfirmationDialog(
    BuildContext context,
    ImportResult result,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Import Makefile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Successfully parsed Makefile:'),
            SizedBox(height: DesignSystem.md),
            Text(
              'File: ${result.fileName}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              'Targets: ${result.targetCount}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            SizedBox(height: DesignSystem.lg),
            Text(
              'Import targets as a new workflow group?',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _performImport(context, result);
            },
            child: Text('Import'),
          ),
        ],
      ),
    );
  }

  /// Show import error dialog
  void _showImportErrorDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Import Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Perform the actual import - add groups to home cubit
  void _performImport(BuildContext context, ImportResult result) {
    try {
      // Add all imported groups to home
      for (final group in result.groups) {
        context.read<HomeCubit>().addGroup(group);
      }

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Successfully imported ${result.targetCount} targets',
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          duration: Duration(seconds: 3),
        ),
      );
    } catch (e) {
      _showImportErrorDialog(context, 'Failed to import: $e');
    }
  }
}
