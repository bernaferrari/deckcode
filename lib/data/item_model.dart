import 'package:json_annotation/json_annotation.dart';

import '../tailwind_colors.dart';
import 'action_model.dart';

part 'item_model.g.dart';

@JsonSerializable()
class ItemModel {
  final String name;
  final AppColorsEnum colorName;
  final List<ActionModel> actions;
  final String? description;

  const ItemModel({
    required this.name,
    required this.colorName,
    required this.actions,
    this.description,
  });

  factory ItemModel.fromJson(Map<String, dynamic> json) =>
      _$ItemModelFromJson(json);

  Map<String, dynamic> toJson() => _$ItemModelToJson(this);
}
