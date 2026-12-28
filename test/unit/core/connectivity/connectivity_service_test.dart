import 'dart:async';

import 'package:base_app/core/connectivity/connectivity_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockConnectivity extends Mock implements Connectivity {}

void main() {
  late _MockConnectivity connectivity;
  late StreamController<List<ConnectivityResult>> changes;
  late ConnectivityService service;

  /// Starts the service with [initial] as the answer of the first check.
  Future<void> start(List<ConnectivityResult> initial) async {
    when(
      () => connectivity.checkConnectivity(),
    ).thenAnswer((_) async => initial);
    await service.init();
  }

  setUp(() {
    connectivity = _MockConnectivity();
    changes = StreamController<List<ConnectivityResult>>.broadcast();
    when(
      () => connectivity.onConnectivityChanged,
    ).thenAnswer((_) => changes.stream);
    service = ConnectivityService(connectivity: connectivity);
    addTearDown(() async {
      await service.dispose();
      await changes.close();
    });
  });

  test('is online until the first check says otherwise', () {
    expect(service.isOnline, isTrue);
  });

  test('a launch with no network starts offline', () async {
    await start([ConnectivityResult.none]);

    expect(service.isOnline, isFalse);
  });

  test('an empty result counts as offline', () async {
    await start([]);

    expect(service.isOnline, isFalse);
  });

  test('going offline and back fires onReconnect once', () async {
    await start([ConnectivityResult.wifi]);
    var reconnects = 0;
    final subscription = service.onReconnect.listen((_) => reconnects++);
    addTearDown(subscription.cancel);

    changes.add([ConnectivityResult.none]);
    await pumpEventQueue();
    expect(service.isOnline, isFalse);
    expect(reconnects, 0);

    changes.add([ConnectivityResult.mobile]);
    await pumpEventQueue();

    expect(service.isOnline, isTrue);
    expect(reconnects, 1);
  });

  test('a change of network that stays online is not a reconnect', () async {
    await start([ConnectivityResult.wifi]);
    var reconnects = 0;
    final subscription = service.onReconnect.listen((_) => reconnects++);
    addTearDown(subscription.cancel);

    changes.add([ConnectivityResult.mobile]);
    await pumpEventQueue();

    expect(service.isOnline, isTrue);
    expect(reconnects, 0);
  });

  test('a failed first check does not throw and stays online', () async {
    when(
      () => connectivity.checkConnectivity(),
    ).thenThrow(Exception('plugin missing'));

    await service.init();

    expect(service.isOnline, isTrue);
  });

  test('init twice listens once', () async {
    await start([ConnectivityResult.wifi]);
    await service.init();

    verify(() => connectivity.onConnectivityChanged).called(1);
  });
}
