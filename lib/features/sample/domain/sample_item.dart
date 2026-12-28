// lib/features/sample/domain/sample_item.dart
//
// EXAMPLE — part of the sample feature (see `sample_repository.dart`).
import 'package:equatable/equatable.dart';

/// What the app means by an item. Pure Dart: the JSON shape stays in
/// `SampleItemModel`, in the data layer.
class SampleItem extends Equatable {
  const SampleItem({required this.id, required this.name});

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}
