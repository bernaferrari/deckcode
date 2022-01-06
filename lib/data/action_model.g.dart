// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'action_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActionModel _$ActionModelFromJson(Map<String, dynamic> json) => ActionModel(
      type: $enumDecode(_$ActionTypeEnumMap, json['type']),
      value: json['value'] as String,
    );

Map<String, dynamic> _$ActionModelToJson(ActionModel instance) =>
    <String, dynamic>{
      'type': _$ActionTypeEnumMap[instance.type],
      'value': instance.value,
    };

const _$ActionTypeEnumMap = {
  ActionType.sh: 'sh',
  ActionType.delay: 'delay',
  ActionType.sound: 'sound',
  ActionType.clipboard: 'clipboard',
  ActionType.notification: 'notification',
  ActionType.rm: 'rm',
  ActionType.rename: 'rename',
};
