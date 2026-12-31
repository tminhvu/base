// lib/features/sample/domain/sample_item.dart
//
// EXAMPLE — part of the sample feature (see `sample_repository.dart`).
import 'package:equatable/equatable.dart';

import '../../../domain/time/offset_time.dart';

/// What the app means by an item. Pure Dart: the JSON shape stays in
/// `SampleItemModel`, in the data layer.
class SampleItem extends Equatable {
  const SampleItem({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  final String id;
  final String name;
  final OffsetTime createdAt;

  @override
  List<Object?> get props => [id, name, createdAt];
}

/// A page of the list, or the pages read so far as one.
class SampleItemPage extends Equatable {
  const SampleItemPage({this.items = const [], this.nextCursor});

  final List<SampleItem> items;

  /// Where the next page starts; null after the last one.
  final String? nextCursor;

  SampleItemPage followedBy(SampleItemPage next) => SampleItemPage(
    items: [...items, ...next.items],
    nextCursor: next.nextCursor,
  );

  @override
  List<Object?> get props => [items, nextCursor];
}
