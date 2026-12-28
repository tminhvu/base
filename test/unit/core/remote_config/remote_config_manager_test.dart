import 'dart:async';

import 'package:base_app/core/remote_config/remote_config_manager.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRemoteConfig extends Mock implements FirebaseRemoteConfig {}

void main() {
  late _MockRemoteConfig remoteConfig;
  late RemoteConfigManager manager;
  late StreamController<RemoteConfigUpdate> updates;

  setUpAll(() {
    registerFallbackValue(
      RemoteConfigSettings(
        fetchTimeout: Duration.zero,
        minimumFetchInterval: Duration.zero,
      ),
    );
  });

  setUp(() {
    remoteConfig = _MockRemoteConfig();
    manager = RemoteConfigManager.forTesting(remoteConfig);
    when(() => remoteConfig.setConfigSettings(any())).thenAnswer((_) async {});
    when(() => remoteConfig.setDefaults(any())).thenAnswer((_) async {});
    // Read by the debug dump after a fetch that worked.
    when(
      () => remoteConfig.lastFetchStatus,
    ).thenReturn(RemoteConfigFetchStatus.success);
    when(() => remoteConfig.lastFetchTime).thenReturn(DateTime(2026));
    when(() => remoteConfig.getAll()).thenReturn({});
    updates = StreamController<RemoteConfigUpdate>.broadcast();
    addTearDown(updates.close);
    when(() => remoteConfig.onConfigUpdated).thenAnswer((_) => updates.stream);
  });

  test(
    'the fetch interval is 12 hours unless a flavor asks for less',
    () async {
      when(() => remoteConfig.fetchAndActivate()).thenAnswer((_) async => true);

      await manager.initConfig();
      await RemoteConfigManager.forTesting(
        remoteConfig,
      ).initConfig(minimumFetchInterval: Duration.zero);

      final settings = verify(
        () => remoteConfig.setConfigSettings(captureAny()),
      ).captured.cast<RemoteConfigSettings>();
      expect(settings.map((s) => s.minimumFetchInterval), [
        const Duration(hours: 12),
        Duration.zero,
      ]);
    },
  );

  test('a change published while the app runs is activated', () async {
    when(() => remoteConfig.fetchAndActivate()).thenAnswer((_) async => true);
    when(() => remoteConfig.activate()).thenAnswer((_) async => true);
    await manager.initConfig();
    await manager.fetched;

    updates.add(RemoteConfigUpdate({'policy_url'}));
    await pumpEventQueue();

    verify(() => remoteConfig.activate()).called(1);
  });

  test('initConfig returns while the fetch is still pending', () async {
    final fetch = Completer<bool>();
    when(() => remoteConfig.fetchAndActivate()).thenAnswer((_) => fetch.future);
    var fetched = false;

    await manager.initConfig();
    unawaited(manager.fetched.then((_) => fetched = true));
    await pumpEventQueue();

    expect(fetched, isFalse);

    fetch.complete(true);
    await manager.fetched;

    expect(fetched, isTrue);
  });

  test('the defaults are set before the fetch starts', () async {
    when(() => remoteConfig.fetchAndActivate()).thenAnswer((_) async => true);

    await manager.initConfig();
    await manager.fetched;

    verifyInOrder([
      () => remoteConfig.setConfigSettings(any()),
      () => remoteConfig.setDefaults(any()),
      () => remoteConfig.fetchAndActivate(),
    ]);
  });

  test('a failed fetch is retried once, then fetched completes', () async {
    when(() => remoteConfig.fetchAndActivate()).thenThrow(Exception('offline'));

    await manager.initConfig();
    await manager.fetched;

    verify(() => remoteConfig.fetchAndActivate()).called(2);
  });

  test('a failed local setup neither throws nor starts a fetch', () async {
    when(
      () => remoteConfig.setConfigSettings(any()),
    ).thenThrow(Exception('no Firebase app'));

    await manager.initConfig();
    await manager.fetched;

    verifyNever(() => remoteConfig.fetchAndActivate());
  });

  test('fetched is complete when initConfig never ran', () async {
    await manager.fetched;

    verifyNever(() => remoteConfig.fetchAndActivate());
  });
}
