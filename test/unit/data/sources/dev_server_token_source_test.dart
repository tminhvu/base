import 'package:base_app/data/sources/auth_token_source.dart';
import 'package:base_app/data/sources/dev_server_token_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late _MockStorage storage;
  late Map<String, String?> kept;

  setUp(() {
    storage = _MockStorage();
    kept = {};
    when(
      () => storage.read(key: any(named: 'key')),
    ).thenAnswer((call) async => kept[call.namedArguments[#key]]);
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((call) async {
      kept[call.namedArguments[#key] as String] =
          call.namedArguments[#value] as String?;
    });
  });

  var made = 0;
  DevServerTokenSource launch({String user = ''}) => DevServerTokenSource(
    storage: storage,
    user: user,
    newId: () => 'made-${++made}',
  );
  setUp(() => made = 0);

  test('an installed app is one user, at every launch', () async {
    final first = launch();
    // The first requests go out together.
    final tokens = await Future.wait([
      first.accessToken(),
      first.accessToken(),
    ]);

    expect(tokens, ['dev-made-1', 'dev-made-1']);
    expect(await launch().accessToken(), 'dev-made-1');
    expect(await first.refreshAccessToken(), 'dev-made-1');
  });

  test('started as someone, it is that one', () async {
    expect(await launch(user: 'lan').accessToken(), 'dev-lan');
    expect(kept, isEmpty);
  });

  test(
    'a storage that fails is no token for now, and is asked again',
    () async {
      final source = launch();
      when(
        () => storage.read(key: any(named: 'key')),
      ).thenThrow(PlatformException(code: 'locked'));
      await expectLater(
        source.accessToken(),
        throwsA(isA<AuthTokenUnavailable>()),
      );

      when(
        () => storage.read(key: any(named: 'key')),
      ).thenAnswer((_) async => 'back');
      expect(await source.accessToken(), 'dev-back');
    },
  );
}
