// lib/data/models/sample/sample_item_model.dart
//
// EXAMPLE — part of the sample feature (see
// `features/sample/domain/sample_repository.dart` for what to delete).
//
// Wire model for one item of `GET /sample-items`. `checked: true` makes a
// shape mismatch throw a `CheckedFromJsonException` that names the class and
// the key; [BaseRepository] turns it into a `ParseFailure`.
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'sample_item_model.g.dart';

@JsonSerializable(checked: true, createToJson: false)
class SampleItemModel extends Equatable {
  const SampleItemModel({required this.id, required this.name});

  factory SampleItemModel.fromJson(Map<String, dynamic> json) =>
      _$SampleItemModelFromJson(json);

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}
