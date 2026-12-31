import 'package:base_app/core/shared/utils/app_version.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  test('the version is `version+build`', () async {
    PackageInfo.setMockInitialValues(
      appName: 'Base App',
      packageName: 'com.example.base_app',
      version: '1.2.3',
      buildNumber: '45',
      buildSignature: '',
    );

    expect(await readAppVersion(), '1.2.3+45');
    expect(await readBuildNumber(), 45);
  });
}
