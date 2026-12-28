// lib/features/sample/domain/sample_repository.dart
//
// EXAMPLE feature — one endpoint from the API to a cubit state, compiled and
// unit-tested so the pattern cannot drift. It has no page: the base ships no
// screens.
//
// A real app deletes all of it:
//   - `lib/features/sample/` and `test/unit/features/sample/`
//   - `lib/data/models/sample/`
//   - `fetchSampleItems` in `lib/data/sources/base_api.dart`
//   - the "Sample feature" registrations in `lib/app/di/di.dart`
// then reruns build_runner.
import '../../../core/exceptions/result.dart';
import 'sample_item.dart';

/// Contract the presentation layer depends on. Returns a [Result]: an
/// implementation never throws across the layer boundary.
abstract class SampleRepository {
  Future<Result<List<SampleItem>>> fetchItems();
}
