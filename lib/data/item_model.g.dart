// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'item_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ItemModel _$ItemModelFromJson(Map<String, dynamic> json) => ItemModel(
      name: json['name'] as String,
      color: $enumDecode(_$AppColorsEnumEnumMap, json['color']),
      actions: (json['actions'] as List<dynamic>)
          .map((e) => ActionModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      notification: NotificationModel.fromJson(
          json['notification'] as Map<String, dynamic>),
      workingDirectory: json['workingDirectory'] as String? ?? '',
      description: json['description'] as String?,
    );

Map<String, dynamic> _$ItemModelToJson(ItemModel instance) {
  final val = <String, dynamic>{
    'name': instance.name,
    'color': _$AppColorsEnumEnumMap[instance.color],
    'actions': instance.actions.map((e) => e.toJson()).toList(),
  };

  void writeNotNull(String key, dynamic value) {
    if (value != null) {
      val[key] = value;
    }
  }

  writeNotNull('description', instance.description);
  val['notification'] = instance.notification.toJson();
  val['workingDirectory'] = instance.workingDirectory;
  return val;
}

const _$AppColorsEnumEnumMap = {
  AppColorsEnum.red: 'red',
  AppColorsEnum.orange: 'orange',
  AppColorsEnum.amber: 'amber',
  AppColorsEnum.yellow: 'yellow',
  AppColorsEnum.lime: 'lime',
  AppColorsEnum.green: 'green',
  AppColorsEnum.emerald: 'emerald',
  AppColorsEnum.teal: 'teal',
  AppColorsEnum.cyan: 'cyan',
  AppColorsEnum.sky: 'sky',
  AppColorsEnum.blue: 'blue',
  AppColorsEnum.indigo: 'indigo',
  AppColorsEnum.violet: 'violet',
  AppColorsEnum.purple: 'purple',
  AppColorsEnum.fuchsia: 'fuchsia',
  AppColorsEnum.pink: 'pink',
  AppColorsEnum.rose: 'rose',
  AppColorsEnum.slate: 'slate',
  AppColorsEnum.gray: 'gray',
  AppColorsEnum.zinc: 'zinc',
  AppColorsEnum.neutral: 'neutral',
  AppColorsEnum.stone: 'stone',
};
