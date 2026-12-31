// EXAMPLE — a page of the sample feature, as sent and as the app has it. Delete
// with the feature.
import 'package:base_app/domain/time/offset_time.dart';
import 'package:base_app/features/sample/domain/sample_item.dart';

const Map<String, Object?> sampleItemPageJson = {
  'items': [
    {
      'id': '2b9e4a10-5c3f-4e6d-8a7b-0f1e2d3c4b5a',
      'name': 'First',
      'createdAt': '2026-12-29T08:30:00+07:00',
    },
  ],
  'nextCursor': null,
};

final SampleItemPage sampleItemPage = SampleItemPage(
  items: [
    SampleItem(
      id: '2b9e4a10-5c3f-4e6d-8a7b-0f1e2d3c4b5a',
      name: 'First',
      createdAt: OffsetTime.parse('2026-12-29T08:30:00+07:00'),
    ),
  ],
);
