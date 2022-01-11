import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'notification_model.g.dart';

@JsonSerializable()
class NotificationModel extends Equatable {
  final bool isEnabled;
  final bool alert;
  final bool sound;

  const NotificationModel({
    required this.isEnabled,
    required this.alert,
    required this.sound,
  });

  NotificationModel copyWith({
    bool? isEnabled,
    bool? alert,
    bool? sound,
  }) =>
      NotificationModel(
        isEnabled: isEnabled ?? this.isEnabled,
        alert: alert ?? this.alert,
        sound: sound ?? this.sound,
      );

  @override
  String toString() =>
      'NotificationModel(isEnabled: $isEnabled, alert: $alert, sound: $sound)';

  factory NotificationModel.fromJson(Map<String, dynamic> json) =>
      _$NotificationModelFromJson(json);

  Map<String, dynamic> toJson() => _$NotificationModelToJson(this);

  @override
  List<Object> get props => [isEnabled, alert, sound];
}
