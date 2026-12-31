// lib/data/models/offset_time_converter.dart

import 'package:json_annotation/json_annotation.dart';

import '../../domain/time/offset_time.dart';

/// A time in the JSON of the app's own backend: `2026-12-30T21:04:00+07:00`.
class OffsetTimeConverter extends JsonConverter<OffsetTime, String> {
  const OffsetTimeConverter();

  @override
  OffsetTime fromJson(String json) => OffsetTime.parse(json);

  @override
  String toJson(OffsetTime object) => '$object';
}
