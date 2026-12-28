// lib/core/admob/model/ad_config.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_config.dart — Parsed ad config (from JSON / remote)      ║
// ║                                                              ║
// ║  Shape is generic (no business fields). If you change the    ║
// ║  shape, regenerate the .g.dart:                              ║
// ║  dart run build_runner build --delete-conflicting-outputs    ║
// ╚══════════════════════════════════════════════════════════════╝

import 'package:flutter_ads/ads_flutter.dart';
import 'package:json_annotation/json_annotation.dart';
import '../utils/ad_floor_converter.dart';

part 'ad_config.g.dart';

@JsonSerializable()
class AdConfig {
  AdConfig({
    required this.showAllAds,
    required this.interInterval,
    required this.adUnits,
  });
  factory AdConfig.fromJson(Map<String, dynamic> json) =>
      _$AdConfigFromJson(json);
  final bool showAllAds;
  final int interInterval;

  /// Map keyed by ad key ("inter_splash", "native_home", ...) → its config.
  /// A Map (instead of a fixed struct) keeps this generic and data-driven.
  @JsonKey(name: 'adUnitsConfig')
  final Map<String, AdUnitDetails> adUnits;

  /// Fast lookup of the ad floors for a given ad key.
  List<AdFloorConfig> getAds(String key) => adUnits[key]?.adFloors ?? [];
}

@JsonSerializable()
class AdUnitDetails {
  AdUnitDetails({required this.adFloors, required this.enable});

  factory AdUnitDetails.fromJson(Map<String, dynamic> json) =>
      _$AdUnitDetailsFromJson(json);
  @AdFloorConverter()
  final List<AdFloorConfig> adFloors;
  final bool enable;
}
