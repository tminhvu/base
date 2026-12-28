import 'package:base_app/core/constants/const_globals.dart';
import 'package:base_app/core/remote_config/remote_config_manager.dart';
import 'package:base_app/core/remote_config/remote_keys.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRemoteConfig extends Mock implements FirebaseRemoteConfig {}

void main() {
  late _MockRemoteConfig remoteConfig;
  late RemoteConfigManager manager;

  setUp(() {
    remoteConfig = _MockRemoteConfig();
    manager = RemoteConfigManager.forTesting(remoteConfig);
  });

  /// Makes the key read as [value].
  void stored(String value) =>
      when(() => remoteConfig.getString(any())).thenReturn(value);

  test('a key is read under its platform prefix', () {
    stored('https://acme.test/privacy');

    manager.getString(RemoteKeys.policyUrl);

    final key = verify(() => remoteConfig.getString(captureAny())).captured;
    expect(key.single, RemoteKeys.policyUrl.platformKey);
    expect(key.single, endsWith('policy_url'));
    expect(key.single, isNot('policy_url'));
  });

  test('the default for a key uses the same prefixed name', () {
    expect(remoteDefaults().keys, contains(RemoteKeys.policyUrl.platformKey));
  });

  test('no default holds a real value', () {
    // Defaults ship in the binary: zero values only.
    for (final value in remoteDefaults().values) {
      expect(value, anyOf('', false, 0, 0.0));
    }
  });

  test('a read that throws gives the fallback, not an error', () {
    when(() => remoteConfig.getString(any())).thenThrow(StateError('no app'));
    when(() => remoteConfig.getBool(any())).thenThrow(StateError('no app'));
    when(() => remoteConfig.getInt(any())).thenThrow(StateError('no app'));
    when(() => remoteConfig.getDouble(any())).thenThrow(StateError('no app'));

    expect(manager.getString(RemoteKeys.policyUrl, fallback: 'x'), 'x');
    expect(manager.getBool(RemoteKeys.policyUrl, fallback: true), isTrue);
    expect(manager.getInt(RemoteKeys.policyUrl, fallback: 7), 7);
    expect(manager.getDouble(RemoteKeys.policyUrl, fallback: 1.5), 1.5);
  });

  test('the privacy URL falls back to the built-in link while blank', () {
    stored('  ');
    expect(manager.privacyPolicyUrl, linkPrivacyPolicy);

    stored('https://acme.test/privacy');
    expect(manager.privacyPolicyUrl, 'https://acme.test/privacy');
  });

  test('getJson reads an object and gives null for anything else', () {
    stored('{"limit": 3}');
    expect(manager.getJson(RemoteKeys.policyUrl), {'limit': 3});

    stored('[1, 2]');
    expect(manager.getJson(RemoteKeys.policyUrl), isNull);

    stored('not json');
    expect(manager.getJson(RemoteKeys.policyUrl), isNull);

    stored('');
    expect(manager.getJson(RemoteKeys.policyUrl), isNull);
  });
}
