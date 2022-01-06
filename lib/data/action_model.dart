import 'package:json_annotation/json_annotation.dart';

import 'action_type.dart';

part 'action_model.g.dart';

@JsonSerializable()
class ActionModel {
  final ActionType type;
  final String value;

  // final List<Extension>? extensions;

  const ActionModel({
    required this.type,
    required this.value,
  });

  factory ActionModel.fromJson(Map<String, dynamic> json) =>
      _$ActionModelFromJson(json);

  Map<String, dynamic> toJson() => _$ActionModelToJson(this);
}
