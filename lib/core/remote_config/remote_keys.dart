// lib/core/remote_config/remote_keys.dart

import 'remote_config_manager.dart';

/// Every Firebase Remote Config key the app reads.
///
/// Keys are declared UNPREFIXED; [platformKey] appends the per-platform
/// prefix at runtime via [RemoteConfigManager.keyFor]. Never hard-code the
/// prefix in a key name.
///
/// Adding a key:
///   1. Add an entry here with its unprefixed Console name.
///   2. Add its zero-value default to [remoteDefaults]
///      (`''` / `false` / `0` — never a real production or secret value).
///   3. Add a typed getter on [RemoteConfigManager].
///   4. Seed the key in Firebase Console PER FLAVOR × PER PLATFORM — a key
///      seeded under the wrong prefix silently reads as the default.
enum RemoteKeys {
  policyUrl('policy_url');

  const RemoteKeys(this.key);

  /// Unprefixed Console key name.
  final String key;

  /// `<platformPrefix><key>` — the name actually read from Remote Config.
  String get platformKey => RemoteConfigManager.keyFor(key);
}

/// Zero-value in-app defaults, applied before `fetchAndActivate` so every
/// getter returns something sane offline / on first launch.
Map<String, Object> remoteDefaults() => {RemoteKeys.policyUrl.platformKey: ''};
