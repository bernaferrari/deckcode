// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_group.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HomeGroup _$HomeGroupFromJson(Map<String, dynamic> json) => HomeGroup(
      name: json['name'] as String,
      description: json['description'] as String?,
      items: (json['items'] as List<dynamic>)
          .map((e) => ItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$HomeGroupToJson(HomeGroup instance) {
  final val = <String, dynamic>{
    'name': instance.name,
  };

  void writeNotNull(String key, dynamic value) {
    if (value != null) {
      val[key] = value;
    }
  }

  writeNotNull('description', instance.description);
  val['items'] = instance.items.map((e) => e.toJson()).toList();
  return val;
}
