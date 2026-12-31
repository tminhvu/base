// lib/data/models/sample/sample_item_model.dart
//
// EXAMPLE — part of the sample feature (see
// `features/sample/domain/sample_repository.dart` for what to delete).
//
// Wire models of `GET /v1/sample-items`. `checked: true` makes a shape mismatch
// throw a `CheckedFromJsonException` that names the class and the key;
// [BaseRepository] turns it into a `ParseFailure`.
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../domain/time/offset_time.dart';
import '../offset_time_converter.dart';

part 'sample_item_model.g.dart';

@JsonSerializable(checked: true, createToJson: false)
class SampleItemPageModel extends Equatable {
  const SampleItemPageModel({required this.items, required this.nextCursor});

  factory SampleItemPageModel.fromJson(Map<String, dynamic> json) =>
      _$SampleItemPageModelFromJson(json);

  final List<SampleItemModel> items;
  final String? nextCursor;

  @override
  List<Object?> get props => [items, nextCursor];
}

@JsonSerializable(checked: true, createToJson: false)
@OffsetTimeConverter()
class SampleItemModel extends Equatable {
  const SampleItemModel({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  factory SampleItemModel.fromJson(Map<String, dynamic> json) =>
      _$SampleItemModelFromJson(json);

  final String id;
  final String name;
  final OffsetTime createdAt;

  @override
  List<Object?> get props => [id, name, createdAt];
}
