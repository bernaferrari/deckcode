// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NotificationModel _$NotificationModelFromJson(Map<String, dynamic> json) =>
    NotificationModel(
      isEnabled: json['isEnabled'] as bool,
      alert: json['alert'] as bool,
      sound: json['sound'] as bool,
    );

Map<String, dynamic> _$NotificationModelToJson(NotificationModel instance) =>
    <String, dynamic>{
      'isEnabled': instance.isEnabled,
      'alert': instance.alert,
      'sound': instance.sound,
    };
