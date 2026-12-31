// lib/features/sample/domain/sample_item_creator.dart
//
// EXAMPLE — part of the sample feature (see `sample_repository.dart`).
import '../../../core/exceptions/result.dart';
import 'sample_item.dart';

/// Adds to the user's items.
abstract class SampleItemCreator {
  /// Sends [item], and gives it as the backend kept it. The same item can be
  /// sent again: the backend knows it by its id, so it is there once.
  Future<Result<SampleItem>> create(SampleItem item);
}
