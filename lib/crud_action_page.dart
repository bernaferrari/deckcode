import 'package:dev_cleaner/app/cubit/data_cubit.dart';
import 'package:dev_cleaner/data/action_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/app.dart';
import 'data/action_type.dart';
import 'details/widgets/action_icon.dart';
import 'dialog_screen_base.dart';
import 'main.dart';

class CRUDActionPage extends StatefulWidget {
  final ActionModel? model;
  final int? index;

  const CRUDActionPage({
    this.model,
    this.index,
    Key? key,
  }) : super(key: key);

  @override
  _CRUDActionPageState createState() => _CRUDActionPageState();
}

class _CRUDActionPageState extends State<CRUDActionPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController valueEditingController =
      TextEditingController(text: widget.model?.value ?? '');

  late final TextEditingController targetEditingController =
      TextEditingController();

  late ActionType dropdownValue = widget.model?.type ?? ActionType.sh;

  late final focus = FocusNode();

  @override
  void dispose() {
    valueEditingController.dispose();
    targetEditingController.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorName = getColorNameFromActionType(dropdownValue);

    final primaryColor = getPrimaryColor(context, colorName);
    final primaryColorWeaker = getPrimaryColorWeaker(context, colorName);
    final backgroundDialogColor = getBackgroundDialogColor(context, colorName);
    final surfaceDialogColor = getSurfaceDialogColor(context, colorName);

    final maxWidth = MediaQuery.of(context).size.width / 2;
    final maxHeight = MediaQuery.of(context).size.height - 32;

    return Align(
      alignment: Alignment.centerRight,
      child: Form(
        key: _formKey,
        child: SizedBox(
          width: maxWidth,
          child: Dialog(
            clipBehavior: Clip.hardEdge,
            backgroundColor: surfaceDialogColor,

            // appBarTitle: widget.model == null ? 'Add' : 'Edit',
            // colorName: colorName,
            // width: maxWidth,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.model == null ? 'Add' : 'Edit',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      clipBehavior: Clip.hardEdge,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: primaryColorWeaker.withOpacity(0.40),
                          width: 1,
                        ),
                        borderRadius:
                            BorderRadius.circular(defaultBorderRadius),
                      ),
                      child: DropdownButton<ActionType>(
                        value: dropdownValue,
                        icon: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8.0),
                          child: Icon(
                            Icons.keyboard_arrow_down,
                            color: primaryColorWeaker,
                          ),
                        ),
                        iconSize: 16,
                        elevation: 0,
                        isExpanded: true,
                        borderRadius:
                            BorderRadius.circular(defaultBorderRadius),
                        dropdownColor: surfaceDialogColor,
                        style: const TextStyle(color: Colors.white),
                        underline: const SizedBox(),
                        onChanged: (ActionType? newValue) {
                          setState(() {
                            dropdownValue = newValue!;
                            FocusScope.of(context).requestFocus(focus);
                          });
                        },
                        autofocus: false,
                        items: ActionType.values
                            .map<DropdownMenuItem<ActionType>>(
                                (ActionType value) {
                          return DropdownMenuItem<ActionType>(
                            value: value,
                            child: Row(
                              children: [
                                const SizedBox(width: 8),
                                ActionIcon(type: value),
                                SizedBox(width: 8),
                                Text(value.name),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                  TextFormField(
                    controller: valueEditingController,
                    onFieldSubmitted: onSubmit,
                    autofocus: true,
                    focusNode: focus,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (value) {
                      // if (value == null || value.isEmpty) {
                      //   return AppLocalizations.of(context).mainDialogValidator;
                      // }
                      return null;
                    },
                    decoration: InputDecoration(
                      filled: true,
                      labelText: 'Value',
                      // labelText: AppLocalizations.of(context).dialogAssetName,
                      labelStyle: TextStyle(color: primaryColor),
                      // border is used when there is an error
                      // border: getInputDecorationBorder(primaryColor),
                      // focusedBorder is used when focused
                      // focusedBorder: getInputDecorationBorder(primaryColor),
                      // enabledBorder is the default, first shown, border.
                      // enabledBorder: getInputDecorationBorder(primaryColor),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      primary: primaryColor,
                      onPrimary: backgroundDialogColor,
                    ),
                    label: Text('Save'),
                    icon: const Icon(Icons.check_rounded),
                    onPressed: onSubmit,
                  ),
                  if (widget.model != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(primary: primaryColor),
                      label: Text('Delete'),
                      icon: const Icon(Icons.delete_outline_outlined),
                      onPressed: onDelete,
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(primary: primaryColor),
                    label: Text('Cancel'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void onSubmit([String? _]) {
    if (_formKey.currentState!.validate()) {
      context
          .read<DataCubit>()
          .addAction(dropdownValue, valueEditingController.text);

      Navigator.of(context).pop();
    }
  }

  void onDelete() {
    context.read<DataCubit>().removeAction(widget.index!);
    // context.read<DataCubit>().db.deleteWallet(widget.previousWallet!.id);
    Navigator.of(context).pop();
  }
}
