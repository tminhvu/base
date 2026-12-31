// lib/features/sample/data/sample_item_creator_fakes.dart
//
// EXAMPLE — part of the sample feature (see
// `../domain/sample_repository.dart`).
import '../../../data/sources/fake/fake_backend.dart';

/// The fake backend keeps nothing: it answers with the item it was sent.
void registerSampleItemCreatorFakes(FakeBackend backend) {
  backend.on('POST', '/v1/sample-items', (request) => request.data);
}
