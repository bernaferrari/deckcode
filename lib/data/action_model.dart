import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

import 'action_type.dart';

part 'action_model.g.dart';

@JsonSerializable()
class ActionModel extends Equatable {
  final ActionType type;
  final String value;

  // final List<Extension>? extensions;

  const ActionModel({
    required this.type,
    required this.value,
  });

  ActionModel copyWith({
    ActionType? type,
    String? value,
  }) =>
      ActionModel(
        type: type ?? this.type,
        value: value ?? this.value,
      );

  @override
  String toString() => 'ActionModel(type: $type, value: $value)';

  factory ActionModel.fromJson(Map<String, dynamic> json) =>
      _$ActionModelFromJson(json);

  Map<String, dynamic> toJson() => _$ActionModelToJson(this);

  @override
  List<Object?> get props => [type, value];
}
