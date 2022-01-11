import 'package:dev_cleaner/data/notification_model.dart';
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

import '../tailwind_colors.dart';
import 'action_model.dart';

part 'item_model.g.dart';

@JsonSerializable()
class ItemModel extends Equatable {
  final String name;
  final AppColorsEnum color;
  final List<ActionModel> actions;
  final String? description;
  final NotificationModel notification;
  final String workingDirectory;

  const ItemModel({
    required this.name,
    required this.color,
    required this.actions,
    required this.notification,
    this.workingDirectory = '',
    this.description,
  });

  ItemModel copyWith({
    String? name,
    AppColorsEnum? color,
    List<ActionModel>? actions,
    String? description,
    NotificationModel? notification,
  }) =>
      ItemModel(
        name: name ?? this.name,
        color: color ?? this.color,
        actions: actions ?? this.actions,
        description: description ?? this.description,
        notification: notification ?? this.notification,
      );

  @override
  String toString() =>
      'ItemModel(name: $name, color: $color, actions: $actions, description: $description)';

  factory ItemModel.fromJson(Map<String, dynamic> json) =>
      _$ItemModelFromJson(json);

  Map<String, dynamic> toJson() => _$ItemModelToJson(this);

  @override
  List<Object?> get props => [
        name,
        color,
        actions,
        description,
        notification,
        workingDirectory,
      ];
}
