// lib/data/sources/base_api.dart
//
// Typed REST client (retrofit) of the app's own backend. Each endpoint is an
// operation of `api.openapi.yaml`, where it is written first; a test fails for
// one that is not there. Add one method per endpoint below —
// retrofit generates the Dio call implementation into `base_api.g.dart`
// after `dart run build_runner build --delete-conflicting-outputs`.
//
// Logging lives in the shared [DioInterceptor] installed by [DioFactory];
// error mapping to `Failure` lives in [BaseRepository]. This class stays
// focused on endpoint shapes only.
//
// For a second backend (different base URL / auth), create another
// `@RestApi()` class next to this one and give it its own Dio from
// `DioFactory.build(...)`.
//
// NOTE: for raw JSON return `Future<dynamic>`, not
// `Future<Map<String, dynamic>>` — retrofit_generator emits
// `dynamic.fromJson(...)` for Map<String, dynamic>, which won't compile.

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/sample/new_sample_item_model.dart';
import '../models/sample/sample_item_model.dart';

part 'base_api.g.dart';

@RestApi()
abstract class BaseApi {
  factory BaseApi(Dio dio, {String? baseUrl}) = _BaseApi;

  // EXAMPLE — the sample feature's endpoints. Delete with the feature (see
  // `features/sample/domain/sample_repository.dart`).
  @GET('/v1/sample-items')
  Future<SampleItemPageModel> fetchSampleItems({
    @Query('cursor') String? cursor,
  });

  @POST('/v1/sample-items')
  Future<SampleItemModel> createSampleItem(@Body() NewSampleItemModel item);

  // new-feature:endpoints (tool/new_feature.dart inserts above this line)
}
