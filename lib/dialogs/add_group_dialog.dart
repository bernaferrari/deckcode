import 'package:dev_cleaner/data/home_group.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Dialog for creating a new group
class AddGroupDialog extends StatefulWidget {
  const AddGroupDialog({Key? key}) : super(key: key);

  @override
  State<AddGroupDialog> createState() => _AddGroupDialogState();
}

class _AddGroupDialogState extends State<AddGroupDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(PhosphorIcons.folderPlus(PhosphorIconsStyle.bold)),
          SizedBox(width: DesignSystem.md),
          Text('Create New Group'),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Group Name *',
                hintText: 'e.g., Development, Deployment, Testing',
                prefixIcon: Icon(PhosphorIcons.folder(PhosphorIconsStyle.regular)),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a group name';
                }
                return null;
              },
              autofocus: true,
            ),
            SizedBox(height: DesignSystem.lg),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: 'Description (optional)',
                hintText: 'What is this group for?',
                prefixIcon: Icon(PhosphorIcons.note(PhosphorIconsStyle.regular)),
              ),
              maxLines: 2,
            ),
            SizedBox(height: DesignSystem.sm),
            Text(
              'Note: After creating the group, you can add workflows to it.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _createGroup,
          icon: Icon(PhosphorIcons.check(PhosphorIconsStyle.regular)),
          label: Text('Create Group'),
        ),
      ],
    );
  }

  void _createGroup() {
    if (_formKey.currentState!.validate()) {
      final group = HomeGroup(
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
          ? ''
          : _descriptionController.text.trim(),
        items: [], // Start with empty items
      );
      Navigator.of(context).pop(group);
    }
  }
}
