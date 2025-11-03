import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/services/workflow_templates.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:dev_cleaner/widgets/animation_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Templates browser dialog for importing workflow templates
class TemplatesBrowserDialog extends StatefulWidget {
  const TemplatesBrowserDialog({Key? key}) : super(key: key);

  @override
  State<TemplatesBrowserDialog> createState() => _TemplatesBrowserDialogState();
}

class _TemplatesBrowserDialogState extends State<TemplatesBrowserDialog> {
  late List<TemplateGroup> allTemplates;
  TemplateGroup? selectedGroup;
  Set<WorkflowTemplate> selectedTemplates = {};
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    allTemplates = WorkflowTemplates.getAllTemplates();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 900,
        height: 600,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            // Header
            _buildHeader(context),
            // Content
            Expanded(
              child: selectedGroup == null
                  ? _buildGroupSelection(context)
                  : _buildTemplateSelection(context),
            ),
            // Footer
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(DesignSystem.lg),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            PhosphorIcons.package(PhosphorIconsStyle.regular),
            size: DesignSystem.iconMedium,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: DesignSystem.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selectedGroup == null ? 'Browse Templates' : selectedGroup!.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                SizedBox(height: DesignSystem.xs),
                Text(
                  selectedGroup == null
                      ? 'Choose a framework to get started'
                      : 'Select templates to import',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (selectedGroup != null)
            TextButton.icon(
              onPressed: () => setState(() {
                selectedGroup = null;
                selectedTemplates.clear();
              }),
              icon: Icon(PhosphorIcons.caretLeft(PhosphorIconsStyle.regular)),
              label: const Text('Back'),
            ),
        ],
      ),
    );
  }

  Widget _buildGroupSelection(BuildContext context) {
    return StaggeredListBuilder(
      itemCount: allTemplates.length,
      staggerDelay: const Duration(milliseconds: 80),
      itemBuilder: (context, index, animation) {
        final group = allTemplates[index];
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: DesignSystem.lg,
            vertical: DesignSystem.md,
          ),
          child: _buildGroupCard(context, group),
        );
      },
    );
  }

  Widget _buildGroupCard(BuildContext context, TemplateGroup group) {
    final color = WorkflowTemplates.getColorForGroup(group.name);
    final colorValue = appColorsMap[color]![500]!;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => selectedGroup = group),
        child: Container(
          padding: EdgeInsets.all(DesignSystem.lg),
          decoration: BoxDecoration(
            color: colorValue.withValues(alpha: 0.1),
            border: Border.all(
              color: colorValue.withValues(alpha: 0.3),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(DesignSystem.md),
                decoration: BoxDecoration(
                  color: colorValue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  group.icon,
                  style: const TextStyle(fontSize: 24),
                ),
              ),
              SizedBox(width: DesignSystem.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    SizedBox(height: DesignSystem.xs),
                    Text(
                      group.description,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: DesignSystem.sm),
                    Text(
                      '${group.templates.length} templates',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colorValue,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(
                PhosphorIcons.caretRight(PhosphorIconsStyle.regular),
                color: colorValue,
                size: DesignSystem.iconMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTemplateSelection(BuildContext context) {
    final templates = selectedGroup!.templates;
    final color = WorkflowTemplates.getColorForGroup(selectedGroup!.name);
    final colorValue = appColorsMap[color]![500]!;

    return Column(
      children: [
        // Search box
        Padding(
          padding: EdgeInsets.all(DesignSystem.lg),
          child: TextField(
            onChanged: (value) => setState(() => searchQuery = value),
            decoration: InputDecoration(
              hintText: 'Search templates...',
              prefixIcon: Icon(
                PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.regular),
                size: DesignSystem.iconSmall,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: DesignSystem.md,
                vertical: DesignSystem.md,
              ),
            ),
          ),
        ),
        // Templates list
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.symmetric(
              horizontal: DesignSystem.lg,
              vertical: DesignSystem.md,
            ),
            itemCount: templates.length,
            itemBuilder: (context, index) {
              final template = templates[index];
              final isSelected = selectedTemplates.contains(template);
              final matchesSearch = searchQuery.isEmpty ||
                  template.name.toLowerCase().contains(searchQuery.toLowerCase()) ||
                  template.description.toLowerCase().contains(searchQuery.toLowerCase());

              if (!matchesSearch) return const SizedBox.shrink();

              return Padding(
                padding: EdgeInsets.only(bottom: DesignSystem.md),
                child: _buildTemplateCard(context, template, isSelected, colorValue),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTemplateCard(
    BuildContext context,
    WorkflowTemplate template,
    bool isSelected,
    Color color,
  ) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() {
          if (isSelected) {
            selectedTemplates.remove(template);
          } else {
            selectedTemplates.add(template);
          }
        }),
        child: Container(
          padding: EdgeInsets.all(DesignSystem.lg),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
            border: Border.all(
              color: isSelected ? color : Theme.of(context).colorScheme.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: color,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: isSelected
                    ? Icon(
                        PhosphorIcons.check(PhosphorIconsStyle.fill),
                        size: 14,
                        color: color,
                      )
                    : null,
              ),
              SizedBox(width: DesignSystem.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.name,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    SizedBox(height: DesignSystem.xs),
                    Text(
                      template.description,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              SizedBox(width: DesignSystem.md),
              Tooltip(
                message: template.commands.join(' && '),
                child: Icon(
                  PhosphorIcons.code(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final color = selectedGroup != null
        ? appColorsMap[WorkflowTemplates.getColorForGroup(selectedGroup!.name)]![500]!
        : Theme.of(context).colorScheme.primary;

    return Container(
      padding: EdgeInsets.all(DesignSystem.lg),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          SizedBox(width: DesignSystem.md),
          ElevatedButton(
            onPressed: selectedTemplates.isEmpty ? null : () => _importSelected(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: selectedTemplates.isEmpty ? null : color,
              disabledBackgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            child: Text(
              selectedTemplates.isEmpty
                  ? 'Select Templates'
                  : 'Import ${selectedTemplates.length} ${selectedTemplates.length == 1 ? 'Template' : 'Templates'}',
            ),
          ),
        ],
      ),
    );
  }

  void _importSelected(BuildContext context) {
    if (selectedGroup == null || selectedTemplates.isEmpty) return;

    try {
      final group = WorkflowTemplates.templateGroupToHomeGroup(
        selectedGroup!,
        selectedTemplates.toList(),
      );

      context.read<HomeCubit>().addGroup(group);

      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Successfully imported ${selectedTemplates.length} ${selectedTemplates.length == 1 ? 'template' : 'templates'} from ${selectedGroup!.name}',
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error importing templates: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
