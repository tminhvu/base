// lib/data/models/sample/new_sample_item_model.dart
//
// EXAMPLE — part of the sample feature (see
// `features/sample/domain/sample_repository.dart` for what to delete).
import 'package:json_annotation/json_annotation.dart';

import '../../../domain/time/offset_time.dart';
import '../offset_time_converter.dart';

part 'new_sample_item_model.g.dart';

/// The body of `POST /v1/sample-items`.
@JsonSerializable(createFactory: false)
@OffsetTimeConverter()
class NewSampleItemModel {
  const NewSampleItemModel({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  final String id;
  final String name;
  final OffsetTime createdAt;

  Map<String, dynamic> toJson() => _$NewSampleItemModelToJson(this);
}
