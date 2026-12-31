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
    '/v1/sample-items',
    (_) => {
      'items': [
        {
          'id': '7c1d2f7a-9d0b-4b52-9f0f-1d4c5b6a7e80',
          'name': 'Second',
          'createdAt': '2026-12-30T21:04:00+07:00',
        },
        {
          'id': '2b9e4a10-5c3f-4e6d-8a7b-0f1e2d3c4b5a',
          'name': 'First',
          'createdAt': '2026-12-29T08:30:00+07:00',
        },
      ],
      'nextCursor': null,
    },
  );
}
