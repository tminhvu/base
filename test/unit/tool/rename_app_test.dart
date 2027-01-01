// Runs the rename tool on a copy of the real template files, so a change to
// one of those files that the tool no longer matches fails here, not in the
// first app made from the template.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/rename_app.dart' as rename_app;

/// The files the tool rewrites.
const _files = [
  'pubspec.yaml',
  'api.openapi.yaml',
  'CHANGELOG.md',
  'lib/core/constants/const_globals.dart',
  'lib/core/remote_config/remote_config_manager.dart',
  'lib/l10n/intl_en.arb',
  'lib/l10n/intl_es.arb',
  'lib/l10n/intl_vi.arb',
  'android/app/build.gradle.kts',
  'android/app/src/main/kotlin/com/example/base_app/MainActivity.kt',
  'ios/Flutter/Debug-dev.xcconfig',
  'ios/Flutter/Release-prod.xcconfig',
  'ios/Runner.xcodeproj/project.pbxproj',
  'test/unit/core/exceptions/result_test.dart',
];

void main() {
  // The tool rewrites the TEMPLATE's values, one time. In an app made from
  // the template they are gone, and so is the reason for this test.
  final isTemplate = File(
    'pubspec.yaml',
  ).readAsStringSync().contains('name: base_app');

  test('every template identity is replaced', () {
    final repo = Directory.current;
    final copy = Directory.systemTemp.createTempSync('rename_app_test');
    addTearDown(() {
      Directory.current = repo;
      copy.deleteSync(recursive: true);
    });
    for (final path in _files) {
      File('${copy.path}/$path').createSync(recursive: true);
      File('${repo.path}/$path').copySync('${copy.path}/$path');
    }
    String read(String path) => File('${copy.path}/$path').readAsStringSync();

    Directory.current = copy;
    rename_app.main([
      '--package=my_app',
      '--name=My App',
      '--android-id=com.acme.myapp',
      '--ios-id=com.acme.myApp',
      '--rc-prefix=app123_',
    ]);
    Directory.current = repo;

    expect(read('pubspec.yaml'), contains('name: my_app'));
    expect(read('api.openapi.yaml'), contains('title: "My App API"'));
    expect(read('CHANGELOG.md'), contains('**My App**'));
    expect(
      read('test/unit/core/exceptions/result_test.dart'),
      contains("import 'package:my_app/core/exceptions/result.dart';"),
    );
    expect(
      read('lib/core/constants/const_globals.dart'),
      allOf(contains("'My App'"), contains('id=com.acme.myapp')),
    );
    for (final arb in ['en', 'es', 'vi']) {
      expect(read('lib/l10n/intl_$arb.arb'), contains('"app_name": "My App"'));
    }
    expect(
      read('android/app/build.gradle.kts'),
      allOf(
        contains('namespace = "com.acme.myapp"'),
        contains('applicationId = "com.acme.myapp"'),
        contains('value = "(DEV) My App"'),
        contains('value = "My App"'),
      ),
    );
    expect(
      read('android/app/src/main/kotlin/com/acme/myapp/MainActivity.kt'),
      contains('package com.acme.myapp'),
    );
    expect(
      Directory(
        '${copy.path}/android/app/src/main/kotlin/com/example',
      ).existsSync(),
      isFalse,
    );
    expect(
      read('ios/Flutter/Debug-dev.xcconfig'),
      contains('PRODUCT_BUNDLE_IDENTIFIER=com.acme.myApp'),
    );
    expect(
      read('ios/Runner.xcodeproj/project.pbxproj'),
      contains('PRODUCT_BUNDLE_IDENTIFIER = com.acme.myApp'),
    );
    expect(
      read('lib/core/remote_config/remote_config_manager.dart'),
      contains("_androidPrefix = 'app123_'"),
    );

    // Nothing of the template is left in the files it rewrites.
    for (final path in _files) {
      if (path.endsWith('MainActivity.kt')) continue;
      expect(
        read(path),
        isNot(
          anyOf(
            // As a whole word: `firebase_app_check` is not the template.
            contains(RegExp(r'\bbase_app\b')),
            contains('Base App'),
            contains('com.example.baseApp'),
            contains('app000_'),
          ),
        ),
        reason: path,
      );
    }
  }, skip: !isTemplate);
}
