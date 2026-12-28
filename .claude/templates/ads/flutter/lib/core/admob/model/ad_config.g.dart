// GENERATED CODE - DO NOT MODIFY BY HAND
// lib/core/admob/model/ad_config.g.dart
// Regenerate after editing ad_config.dart:
//   dart run build_runner build --delete-conflicting-outputs

part of 'ad_config.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AdConfig _$AdConfigFromJson(Map<String, dynamic> json) => AdConfig(
  showAllAds: json['showAllAds'] as bool,
  interInterval: (json['interInterval'] as num).toInt(),
  adUnits: (json['adUnitsConfig'] as Map<String, dynamic>).map(
    (k, e) => MapEntry(k, AdUnitDetails.fromJson(e as Map<String, dynamic>)),
  ),
);

Map<String, dynamic> _$AdConfigToJson(AdConfig instance) => <String, dynamic>{
  'showAllAds': instance.showAllAds,
  'interInterval': instance.interInterval,
  'adUnitsConfig': instance.adUnits,
};

AdUnitDetails _$AdUnitDetailsFromJson(Map<String, dynamic> json) =>
    AdUnitDetails(
      adFloors: (json['adFloors'] as List<dynamic>)
          .map(
            (e) => const AdFloorConverter().fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      enable: json['enable'] as bool,
    );

Map<String, dynamic> _$AdUnitDetailsToJson(
  AdUnitDetails instance,
) => <String, dynamic>{
  'adFloors': instance.adFloors.map(const AdFloorConverter().toJson).toList(),
  'enable': instance.enable,
};
