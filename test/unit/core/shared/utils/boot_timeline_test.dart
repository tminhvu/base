import 'package:base_app/core/shared/utils/boot_timeline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each mark records the time since the mark before it', () {
    var now = 0;
    final timeline = BootTimeline(clock: () => now);

    now = 250;
    timeline.mark('firebase');
    now = 290;
    timeline.mark('di');
    now = 412;
    timeline.mark('services');

    expect(timeline.summary, '412 ms: firebase 250 · di 40 · services 122');
  });
}
