// lib/features/sample/data/sample_item_creator_impl.dart
//
// EXAMPLE — part of the sample feature (see
// `../domain/sample_repository.dart`).
import '../../../core/exceptions/result.dart';
import '../../../data/models/sample/new_sample_item_model.dart';
import '../../../data/repositories/repository.dart';
import '../../../data/sources/base_api.dart';
import '../domain/sample_item.dart';
import '../domain/sample_item_creator.dart';
import 'sample_repository_impl.dart';

class SampleItemCreatorImpl extends BaseRepository
    implements SampleItemCreator {
  const SampleItemCreatorImpl({required this.api});

  final BaseApi api;

  @override
  Future<Result<SampleItem>> create(SampleItem item) => request(
    () async => SampleRepositoryImpl.toEntity(
      await api.createSampleItem(
        NewSampleItemModel(
          id: item.id,
          name: item.name,
          createdAt: item.createdAt,
        ),
      ),
    ),
  );
}
