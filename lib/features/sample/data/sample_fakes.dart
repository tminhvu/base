// lib/features/sample/data/sample_fakes.dart
//
// EXAMPLE — part of the sample feature (see
// `../domain/sample_repository.dart`).
import '../../../data/sources/fake/fake_backend.dart';

/// The answers of this feature's endpoints when the app runs on the fake
/// backend (`--dart-define=FAKE_API=true`).
void registerSampleFakes(FakeBackend backend) {
  backend.on(
    'GET',
    '/sample-items',
    (_) => [
      {'id': 1, 'name': 'First'},
      {'id': 2, 'name': 'Second'},
      {'id': 3, 'name': 'Third'},
    ],
  );
}
