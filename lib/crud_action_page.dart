import 'package:code_text_field/code_text_field.dart';
import 'package:dev_cleaner/app/cubit/detail_cubit.dart';
import 'package:dev_cleaner/data/action_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_highlight/themes/monokai.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:highlight/languages/bash.dart';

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

  late final CodeController codeController = CodeController(
    text: widget.model?.value ?? '',
    language: bash,
    // theme: monokaiTheme,
  );

  late final TextEditingController targetEditingController =
      TextEditingController();

  late ActionType dropdownValue = widget.model?.type ?? ActionType.sh;

  late final focus = FocusNode();

  @override
  void dispose() {
    valueEditingController.dispose();
    targetEditingController.dispose();
    focus.dispose();
    codeController.dispose();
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
              child: SingleChildScrollView(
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
                            color: primaryColorWeaker.withValues(alpha: 0.40),
                            width: 1,
                          ),
                          borderRadius:
                              BorderRadius.circular(defaultBorderRadius),
                        ),
                        child: DropdownButton<ActionType>(
                          value: dropdownValue,
                          icon: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 8.0),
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
                    // CodeEditor(
                    //   codeController: codeController,
                    // ),
                    SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 2000),
                      child: TextFormField(
                        keyboardType: TextInputType.multiline,
                        controller: codeController,
                        onFieldSubmitted: onSubmit,
                        autofocus: true,
                        focusNode: focus,
                        minLines: 3,
                        maxLines: null,

                        // textCapitalization: TextCapitalization.sentences,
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
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        foregroundColor: backgroundDialogColor,
                        backgroundColor: primaryColor,
                      ),
                      label: Text('Save'),
                      icon: const Icon(Icons.check_rounded),
                      onPressed: onSubmit,
                    ),
                    if (widget.model != null) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: primaryColor),
                        label: Text('Delete'),
                        icon: const Icon(Icons.delete_outline_outlined),
                        onPressed: onDelete,
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextButton.icon(
                      style:
                          TextButton.styleFrom(foregroundColor: primaryColor),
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
      ),
    );
  }

  void onSubmit([String? _]) {
    if (_formKey.currentState!.validate()) {
      context
          .read<DetailCubit>()
          .addAction(dropdownValue, valueEditingController.text);

      Navigator.of(context).pop();
    }
  }

  void onDelete() {
    context.read<DetailCubit>().removeAction(widget.index!);
    // context.read<DataCubit>().db.deleteWallet(widget.previousWallet!.id);
    Navigator.of(context).pop();
  }
}

class CodeEditor extends StatefulWidget {
  final CodeController? codeController;

  const CodeEditor({
    required this.codeController,
    Key? key,
  }) : super(key: key);

  @override
  _CodeEditorState createState() => _CodeEditorState();
}

class _CodeEditorState extends State<CodeEditor> {
  @override
  void initState() {
    super.initState();
    // widget.codeController?.text = widget.source;
  }

  @override
  void dispose() {
    widget.codeController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(),
      child: CodeField(
        controller: widget.codeController!,
        lineNumberStyle: LineNumberStyle(
            // textStyle: TextStyle(color: Colors.transparent),
            // margin: 64,
            // width: 0,
            ),
        minLines: 3,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(defaultBorderRadius),
          border: Border.all(
            color: Theme.of(context).colorScheme.onSurface,
            width: 1,
          ),
        ),
        // padding: EdgeInsets.all(8),
        // wrap: true,
        textStyle: GoogleFonts.jetBrainsMono(
          fontSize: 13,
        ),
      ),
    );
  }
}
