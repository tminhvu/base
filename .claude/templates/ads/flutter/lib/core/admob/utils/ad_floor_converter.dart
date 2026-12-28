// lib/core/admob/utils/ad_floor_converter.dart
import 'package:flutter_ads/ads_flutter.dart';
import 'package:json_annotation/json_annotation.dart';

/// json_serializable converter for flutter_ads' [AdFloorConfig].
class AdFloorConverter
    implements JsonConverter<AdFloorConfig, Map<String, dynamic>> {
  const AdFloorConverter();

  @override
  AdFloorConfig fromJson(Map<String, dynamic> json) =>
      AdFloorConfig.fromJson(json);

  @override
  Map<String, dynamic> toJson(AdFloorConfig object) => object.toJson();
}
