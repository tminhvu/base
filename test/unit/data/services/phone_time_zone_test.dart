import 'package:base_app/data/services/phone_time_zone.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('the phone’s own zone is the local one', () async {
    await loadPhoneTimeZone(readName: () async => 'Asia/Ho_Chi_Minh');

    expect(tz.local.name, 'Asia/Ho_Chi_Minh');
  });

  final unknown = <String, Future<String> Function()>{
    'a name the database does not have': () async => 'GMT+07:00',
    'no name at all': () async => throw Exception('no zone'),
    'an answer of another kind': () async => throw TypeError(),
  };
  unknown.forEach((what, readName) {
    test('$what leaves UTC, and the moment scheduled stays right', () async {
      await loadPhoneTimeZone(readName: readName);

      expect(tz.local.name, 'Etc/UTC');
      final moment = DateTime(2026, 12, 31, 20);
      expect(
        tz.TZDateTime.from(moment, tz.local).isAtSameMomentAs(moment),
        isTrue,
      );
    });
  });
}
