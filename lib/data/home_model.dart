import 'package:dev_cleaner/data/home_group.dart';
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'home_model.g.dart';

@JsonSerializable()
class HomeModel extends Equatable {
  final String name;
  final String? description;
  final List<HomeGroup> groups;

  const HomeModel({
    required this.name,
    required this.description,
    required this.groups,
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

  factory HomeModel.fromJson(Map<String, dynamic> json) =>
      _$HomeModelFromJson(json);

  Map<String, dynamic> toJson() => _$HomeModelToJson(this);

  @override
  List<Object?> get props => [name, description, groups];
}
