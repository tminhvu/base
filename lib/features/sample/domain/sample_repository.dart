// lib/features/sample/domain/sample_repository.dart
//
// EXAMPLE feature — a list of the user's own that they add to: from
// `api.openapi.yaml` to a plain page, compiled and tested so the pattern
// cannot drift. What adds to the list is in files of its own
// (`sample_item_creator.dart` and on), as most features only read;
// `tool/new_feature.dart` writes the reading part.
//
// A real app deletes all of it:
//   - `lib/features/sample/` and `test/unit/features/sample/`
//   - `lib/data/models/sample/`
//   - its two endpoints in `lib/data/sources/base_api.dart`
//   - the "Sample feature" registrations in `lib/app/di/di.dart`
//   - its route in `lib/app/navigation/app_router.dart` and its button in
//     `lib/features/home/presentation/home_page.dart`
//   - `/v1/sample-items`, `SampleItem`, `SampleItemPage` and the `sample` tag in
//     `api.openapi.yaml`
//   - the files named `sample_items` under `tool/dev_server/`, with their lines
//     in `src/app.js` and `src/operations/index.js`
//   - `test/integration/dev_server/sample_over_dev_server_test.dart`
// It puts its first feature in the sample's place, a rename as both have one
// shape, in `{api_over_http,auth_refresh_over_http,app_wiring}_test.dart` of
// `test/integration/` and in `test/support/sample_items.dart`. Then it runs
// `dart run tool/contract/build.dart` and build_runner.
import '../../../core/exceptions/result.dart';
import 'sample_item.dart';

/// Contract the presentation layer depends on. Returns a [Result]: an
/// implementation never throws across the layer boundary.
abstract class SampleRepository {
  /// The page at [cursor], the `nextCursor` of the one before; the first page
  /// without one.
  Future<Result<SampleItemPage>> fetchItems({String? cursor});
}
