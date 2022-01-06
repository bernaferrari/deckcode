import 'package:flutter/material.dart';

import 'data/action_type.dart';
import 'dialog_screen_base.dart';
import 'main.dart';



class CRUDActionPage extends StatefulWidget {
  final int? previousWallet;
  final int userId;

  const CRUDActionPage({
    this.userId = 0,
    this.previousWallet,
    Key? key,
  }) : super(key: key);

  @override
  _CRUDActionPageState createState() => _CRUDActionPageState();
}

class _CRUDActionPageState extends State<CRUDActionPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController nameEditingController =
      TextEditingController(); //text: widget.previousWallet?.name);

  late final TextEditingController targetEditingController =
      TextEditingController();

  late ActionType dropdownValue = ActionType.sh;

  @override
  void dispose() {
    nameEditingController.dispose();
    targetEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorName = getColorNameFromActionType(dropdownValue);

    final primaryColor = getPrimaryColor(context, colorName);
    final primaryColorWeaker = getPrimaryColorWeaker(context, colorName);
    final backgroundDialogColor = getBackgroundDialogColor(context, colorName);
    final surfaceDialogColor = getSurfaceDialogColor(context, colorName);

    return Form(
      key: _formKey,
      child: DialogScreenBase(
        appBarTitle: widget.previousWallet == null ? 'Add' : 'Edit',
        backgroundDialogColor: backgroundDialogColor,
        colorName: colorName,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: primaryColorWeaker.withOpacity(0.40),
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(10),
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
                elevation: 8,
                isExpanded: true,
                borderRadius: BorderRadius.circular(10),
                dropdownColor: surfaceDialogColor,
                style: const TextStyle(color: Colors.white),
                underline: const SizedBox(),
                onChanged: (ActionType? newValue) {
                  setState(() {
                    dropdownValue = newValue!;
                  });
                },
                items: ActionType.values
                    .map<DropdownMenuItem<ActionType>>((ActionType value) {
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
            controller: nameEditingController,
            onFieldSubmitted: onSubmit,
            autofocus: true,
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
              border: getInputDecorationBorder(primaryColor),
              // focusedBorder is used when focused
              focusedBorder: getInputDecorationBorder(primaryColor),
              // enabledBorder is the default, first shown, border.
              enabledBorder: getInputDecorationBorder(primaryColor),
            ),
          ),
          const SizedBox(height: 16),
          // Container(
          //   decoration: BoxDecoration(
          //     color: primaryColorWeaker.withOpacity(0.10),
          //     borderRadius: BorderRadius.circular(16.0),
          //   ),
          //   padding: const EdgeInsets.all(20),
          //   child: Row(
          //     children: [
          //       Expanded(
          //         child: Column(
          //           mainAxisAlignment: MainAxisAlignment.start,
          //           crossAxisAlignment: CrossAxisAlignment.start,
          //           mainAxisSize: MainAxisSize.min,
          //           children: [
          //             Text(
          //               'optional',
          //               style: Theme.of(context)
          //                   .textTheme
          //                   .overline!
          //                   .copyWith(color: primaryColor),
          //             ),
          //             const SizedBox(height: 8),
          //             Text(
          //               'how much',
          //               style: Theme.of(context).textTheme.caption,
          //             ),
          //           ],
          //         ),
          //       ),
          //       const SizedBox(width: 24),
          //       Expanded(
          //         child: Column(
          //           mainAxisAlignment: MainAxisAlignment.start,
          //           crossAxisAlignment: CrossAxisAlignment.start,
          //           mainAxisSize: MainAxisSize.min,
          //           children: [
          //             TextFormField(
          //               controller: targetEditingController,
          //               onFieldSubmitted: onSubmit,
          //               validator: (value) {
          //                 // No validator for target.
          //                 return null;
          //               },
          //               textAlign: TextAlign.right,
          //               keyboardType: TextInputType.number,
          //               inputFormatters: <TextInputFormatter>[
          //                 FilteringTextInputFormatter.allow(
          //                     RegExp(r'^-?[0-9]*')),
          //               ],
          //               decoration: InputDecoration(
          //                 labelText: 'target',
          //                 filled: true,
          //                 suffixText: ".00 %",
          //                 labelStyle: TextStyle(color: primaryColorWeaker),
          //                 // border is used when there is an error
          //                 border: getInputDecorationBorder(primaryColorWeaker),
          //                 // focusedBorder is used when focused
          //                 focusedBorder:
          //                     getInputDecorationBorder(primaryColorWeaker),
          //                 // enabledBorder is the default, first shown, border.
          //                 enabledBorder:
          //                     getInputDecorationBorder(primaryColorWeaker),
          //               ),
          //             ),
          //           ],
          //         ),
          //       ),
          //     ],
          //   ),
          // ),
          // const SizedBox(height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              primary: primaryColor,
              onPrimary: backgroundDialogColor,
            ),
            label: Text('Save'),
            icon: const Icon(Icons.check_rounded),
            onPressed: onSubmit,
          ),
          if (widget.previousWallet != null) ...[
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
    );
  }

  void onSubmit([String? value]) {
    if (_formKey.currentState!.validate()) {
      // context.read<DataCubit>().db;
      //
      // if (widget.previousWallet == null) {
      //   BlocProvider.of<DataCubit>(context).db.createGroup(
      //         id: widget.userId,
      //         name: nameEditingController.text,
      //         colorName: colorName,
      //         targetPercent:
      //             double.tryParse(targetEditingController.text) ?? -1,
      //       );
      // } else {
      //   context.read<DataCubit>().db.editWallet(
      //         widget.previousWallet!.copyWith(
      //           name: nameEditingController.text,
      //           colorName: colorName,
      //           targetPercent:
      //               double.tryParse(targetEditingController.text) ?? -1,
      //         ),
      //       );
      // }

      Navigator.of(context).pop();
    }
  }

  void onDelete() {
    // context.read<DataCubit>().db.deleteWallet(widget.previousWallet!.id);
    Navigator.of(context).pop();
  }
}
