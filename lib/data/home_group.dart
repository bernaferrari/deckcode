import 'package:dev_cleaner/data/notification_model.dart';
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

import '../tailwind_colors.dart';
import 'action_model.dart';
import 'item_model.dart';

part 'home_group.g.dart';

@JsonSerializable()
class HomeGroup extends Equatable {
  final String name;
  final String? description;
  final List<ItemModel> items;

  const HomeGroup({
    required this.name,
    required this.description,
    required this.items,
  });

  // ItemModel copyWith({
  //   String? name,
  //   AppColorsEnum? color,
  //   List<ActionModel>? actions,
  //   String? description,
  //   NotificationModel? notification,
  // }) =>
  //     ItemModel(
  //       name: name ?? this.name,
  //       color: color ?? this.color,
  //       actions: actions ?? this.actions,
  //       description: description ?? this.description,
  //       notification: notification ?? this.notification,
  //     );

  // @override
  // String toString() =>
  //     'ItemModel(name: $name, color: $color, actions: $actions, description: $description)';

  factory HomeGroup.fromJson(Map<String, dynamic> json) =>
      _$HomeGroupFromJson(json);

  Map<String, dynamic> toJson() => _$HomeGroupToJson(this);

  @override
  List<Object?> get props => [name, description, items];
}
