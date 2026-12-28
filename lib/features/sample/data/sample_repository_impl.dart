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
  Future<Result<List<SampleItem>>> fetchItems() => request(
    () async => (await api.fetchSampleItems()).map(_toEntity).toList(),
  );

  // The mapping lives here, not on the model: `data/` must not import a
  // feature.
  static SampleItem _toEntity(SampleItemModel model) =>
      SampleItem(id: model.id, name: model.name);
}
