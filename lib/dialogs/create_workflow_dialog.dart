import 'package:dev_cleaner/data/action_model.dart';
import 'package:dev_cleaner/data/action_type.dart';
import 'package:dev_cleaner/data/item_model.dart';
import 'package:dev_cleaner/data/notification_model.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Dialog for creating a new workflow
class CreateWorkflowDialog extends StatefulWidget {
  final String? groupName;

  const CreateWorkflowDialog({
    this.groupName,
    Key? key,
  }) : super(key: key);

  @override
  State<CreateWorkflowDialog> createState() => _CreateWorkflowDialogState();
}

class _CreateWorkflowDialogState extends State<CreateWorkflowDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final List<ActionModel> _actions = [];

  AppColorsEnum _selectedColor = AppColorsEnum.blue;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 600,
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: EdgeInsets.all(DesignSystem.lg),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    PhosphorIcons.plus(PhosphorIconsStyle.bold),
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                  SizedBox(width: DesignSystem.md),
                  Expanded(
                    child: Text(
                      'Create New Workflow',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(PhosphorIcons.x(PhosphorIconsStyle.regular)),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            // Body
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(DesignSystem.lg),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Name field
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Workflow Name *',
                          hintText: 'e.g., Build and Deploy',
                          prefixIcon: Icon(PhosphorIcons.textAa(PhosphorIconsStyle.regular)),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a workflow name';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: DesignSystem.lg),

                      // Description field
                      TextFormField(
                        controller: _descriptionController,
                        decoration: InputDecoration(
                          labelText: 'Description (optional)',
                          hintText: 'What does this workflow do?',
                          prefixIcon: Icon(PhosphorIcons.note(PhosphorIconsStyle.regular)),
                        ),
                        maxLines: 2,
                      ),
                      SizedBox(height: DesignSystem.lg),

                      // Color picker
                      Text(
                        'Color',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      SizedBox(height: DesignSystem.sm),
                      Wrap(
                        spacing: DesignSystem.sm,
                        runSpacing: DesignSystem.sm,
                        children: AppColorsEnum.values.map((color) {
                          final isSelected = color == _selectedColor;
                          return InkWell(
                            onTap: () => setState(() => _selectedColor = color),
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: appColorsMap[color]![500],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                              child: isSelected
                                ? Icon(
                                    PhosphorIcons.check(PhosphorIconsStyle.bold),
                                    color: Colors.white,
                                  )
                                : null,
                            ),
                          );
                        }).toList(),
                      ),
                      SizedBox(height: DesignSystem.lg),

                      // Actions section
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Actions',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          TextButton.icon(
                            onPressed: _addAction,
                            icon: Icon(PhosphorIcons.plus(PhosphorIconsStyle.regular)),
                            label: Text('Add Action'),
                          ),
                        ],
                      ),
                      SizedBox(height: DesignSystem.sm),

                      // Actions list
                      if (_actions.isEmpty)
                        Container(
                          padding: EdgeInsets.all(DesignSystem.lg),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                PhosphorIcons.terminal(PhosphorIconsStyle.regular),
                                size: 48,
                                color: Theme.of(context).colorScheme.outline,
                              ),
                              SizedBox(height: DesignSystem.sm),
                              Text(
                                'No actions yet',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              Text(
                                'Click "Add Action" to add commands',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...List.generate(_actions.length, (index) {
                          final action = _actions[index];
                          return Container(
                            margin: EdgeInsets.only(bottom: DesignSystem.sm),
                            padding: EdgeInsets.all(DesignSystem.md),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.all(DesignSystem.sm),
                                  decoration: BoxDecoration(
                                    color: _getActionColor(action.type),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Icon(
                                    _getActionIcon(action.type),
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: DesignSystem.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _getActionTypeName(action.type),
                                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: Theme.of(context).colorScheme.outline,
                                        ),
                                      ),
                                      Text(
                                        action.value,
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontFamily: 'monospace',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(PhosphorIcons.pencil(PhosphorIconsStyle.regular)),
                                  iconSize: 18,
                                  onPressed: () => _editAction(index),
                                ),
                                IconButton(
                                  icon: Icon(PhosphorIcons.trash(PhosphorIconsStyle.regular)),
                                  iconSize: 18,
                                  onPressed: () => setState(() => _actions.removeAt(index)),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
            ),
            // Footer
            Container(
              padding: EdgeInsets.all(DesignSystem.lg),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Cancel'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _actions.isEmpty ? null : _saveWorkflow,
                    icon: Icon(PhosphorIcons.check(PhosphorIconsStyle.regular)),
                    label: Text('Create Workflow'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addAction() async {
    final action = await showDialog<ActionModel>(
      context: context,
      builder: (context) => AddActionDialog(),
    );
    if (action != null) {
      setState(() => _actions.add(action));
    }
  }

  void _editAction(int index) async {
    final action = await showDialog<ActionModel>(
      context: context,
      builder: (context) => AddActionDialog(initialAction: _actions[index]),
    );
    if (action != null) {
      setState(() => _actions[index] = action);
    }
  }

  void _saveWorkflow() {
    if (_formKey.currentState!.validate()) {
      final workflow = ItemModel(
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
        actions: _actions,
        color: _selectedColor,
        notification: NotificationModel(
          alert: false,
          isEnabled: false,
          sound: false,
        ),
      );
      Navigator.of(context).pop(workflow);
    }
  }

  Color _getActionColor(ActionType type) {
    switch (type) {
      case ActionType.sh:
        return Colors.grey;
      case ActionType.cd:
        return Colors.purple;
      case ActionType.rename:
        return Colors.green;
      case ActionType.rm:
        return Colors.red;
      case ActionType.delay:
        return Colors.blue;
    }
  }

  IconData _getActionIcon(ActionType type) {
    switch (type) {
      case ActionType.sh:
        return PhosphorIcons.terminal(PhosphorIconsStyle.fill);
      case ActionType.cd:
        return PhosphorIcons.folder(PhosphorIconsStyle.fill);
      case ActionType.rename:
        return PhosphorIcons.pencil(PhosphorIconsStyle.fill);
      case ActionType.rm:
        return PhosphorIcons.trash(PhosphorIconsStyle.fill);
      case ActionType.delay:
        return PhosphorIcons.clock(PhosphorIconsStyle.fill);
    }
  }

  String _getActionTypeName(ActionType type) {
    switch (type) {
      case ActionType.sh:
        return 'Shell Command';
      case ActionType.cd:
        return 'Change Directory';
      case ActionType.rename:
        return 'Rename';
      case ActionType.rm:
        return 'Remove File';
      case ActionType.delay:
        return 'Delay';
    }
  }
}

/// Dialog for adding/editing a single action
class AddActionDialog extends StatefulWidget {
  final ActionModel? initialAction;

  const AddActionDialog({this.initialAction, Key? key}) : super(key: key);

  @override
  State<AddActionDialog> createState() => _AddActionDialogState();
}

class _AddActionDialogState extends State<AddActionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _valueController = TextEditingController();
  late ActionType _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialAction?.type ?? ActionType.sh;
    _valueController.text = widget.initialAction?.value ?? '';
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initialAction == null ? 'Add Action' : 'Edit Action'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<ActionType>(
              initialValue: _selectedType,
              decoration: InputDecoration(
                labelText: 'Action Type',
                prefixIcon: Icon(PhosphorIcons.listChecks(PhosphorIconsStyle.regular)),
              ),
              items: ActionType.values.map((type) {
                return DropdownMenuItem(
                  value: type,
                  child: Row(
                    children: [
                      Icon(_getActionIcon(type), size: 18),
                      SizedBox(width: DesignSystem.sm),
                      Text(_getActionTypeName(type)),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedType = value);
                }
              },
            ),
            SizedBox(height: DesignSystem.lg),
            TextFormField(
              controller: _valueController,
              decoration: InputDecoration(
                labelText: _getFieldLabel(),
                hintText: _getFieldHint(),
                prefixIcon: Icon(PhosphorIcons.terminal(PhosphorIconsStyle.regular)),
              ),
              maxLines: _selectedType == ActionType.sh ? 3 : 1,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a value';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saveAction,
          child: Text(widget.initialAction == null ? 'Add' : 'Save'),
        ),
      ],
    );
  }

  String _getFieldLabel() {
    switch (_selectedType) {
      case ActionType.sh:
        return 'Command';
      case ActionType.cd:
        return 'Directory Path';
      case ActionType.rename:
        return 'New Name';
      case ActionType.rm:
        return 'File Path';
      case ActionType.delay:
        return 'Seconds';
    }
  }

  String _getFieldHint() {
    switch (_selectedType) {
      case ActionType.sh:
        return 'e.g., npm install && npm run build';
      case ActionType.cd:
        return 'e.g., /path/to/directory';
      case ActionType.rename:
        return 'e.g., new-filename.txt';
      case ActionType.rm:
        return 'e.g., /path/to/file.txt';
      case ActionType.delay:
        return 'e.g., 5';
    }
  }

  IconData _getActionIcon(ActionType type) {
    switch (type) {
      case ActionType.sh:
        return PhosphorIcons.terminal(PhosphorIconsStyle.fill);
      case ActionType.cd:
        return PhosphorIcons.folder(PhosphorIconsStyle.fill);
      case ActionType.rename:
        return PhosphorIcons.pencil(PhosphorIconsStyle.fill);
      case ActionType.rm:
        return PhosphorIcons.trash(PhosphorIconsStyle.fill);
      case ActionType.delay:
        return PhosphorIcons.clock(PhosphorIconsStyle.fill);
    }
  }

  String _getActionTypeName(ActionType type) {
    switch (type) {
      case ActionType.sh:
        return 'Shell Command';
      case ActionType.cd:
        return 'Change Directory';
      case ActionType.rename:
        return 'Rename';
      case ActionType.rm:
        return 'Remove File';
      case ActionType.delay:
        return 'Delay';
    }
  }

  void _saveAction() {
    if (_formKey.currentState!.validate()) {
      final action = ActionModel(
        type: _selectedType,
        value: _valueController.text.trim(),
      );
      Navigator.of(context).pop(action);
    }
  }
}
