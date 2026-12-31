// lib/features/sample/data/sample_repository_impl.dart
//
// EXAMPLE — part of the sample feature (see
// `../domain/sample_repository.dart`).
import '../../../core/exceptions/result.dart';
import '../../../data/models/sample/sample_item_model.dart';
import '../../../data/repositories/repository.dart';
import '../../../data/sources/base_api.dart';
import '../domain/sample_item.dart';
import '../domain/sample_repository.dart';

class SampleRepositoryImpl extends BaseRepository implements SampleRepository {
  const SampleRepositoryImpl({required this.api});

  final BaseApi api;

  @override
  Future<Result<SampleItemPage>> fetchItems({String? cursor}) =>
      request(() async => _toPage(await api.fetchSampleItems(cursor: cursor)));

  // The mapping lives here, not on the model: `data/` must not import a
  // feature.
  static SampleItemPage _toPage(SampleItemPageModel model) => SampleItemPage(
    items: [for (final item in model.items) toEntity(item)],
    nextCursor: model.nextCursor,
  );

  static SampleItem toEntity(SampleItemModel model) =>
      SampleItem(id: model.id, name: model.name, createdAt: model.createdAt);
}
