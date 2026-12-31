// lib/core/shared/utils/app_version.dart
//
// Reads the app version — shared by telemetry (Firestore reports, Crashlytics
// keys) and UI, in one `version+build` format so the number a user sees on
// the device matches the number in a report.
//
// Source: pubspec.yaml `version: x.y.z+n` → embedded into the platform
// manifests at build time → read back at runtime by package_info_plus.
// Never breaks the caller: returns 'unknown' if the version can't be read.

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// `1.2.3+45` — version + build number, or 'unknown' if PackageInfo fails.
Future<String> readAppVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return '${info.version}+${info.buildNumber}';
  } on Object catch (e) {
    debugPrint('[readAppVersion] PackageInfo fail: $e');
    return 'unknown';
  }
}

/// `45` — the build number alone, or null if PackageInfo fails.
Future<int?> readBuildNumber() async {
  try {
    return int.tryParse((await PackageInfo.fromPlatform()).buildNumber);
  } on Object catch (e) {
    debugPrint('[readBuildNumber] PackageInfo fail: $e');
    return null;
  }
}
