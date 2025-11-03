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

Map<String, dynamic> _$HomeGroupToJson(HomeGroup instance) => <String, dynamic>{
  'name': instance.name,
  'description': ?instance.description,
  'items': instance.items.map((e) => e.toJson()).toList(),
};
