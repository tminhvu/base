// The build step that puts Firebase's file into the iPhone app, run as Xcode
// runs it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late File inApp;

  setUp(() {
    root = Directory.systemTemp.createTempSync('copy_google_service_test');
    addTearDown(() => root.deleteSync(recursive: true));
    inApp = File('${root.path}/built/Runner.app/GoogleService-Info.plist')
      ..parent.createSync(recursive: true);
  });

  void addPlist(String flavor) =>
      File('${root.path}/config/$flavor/GoogleService-Info.plist')
        ..createSync(recursive: true)
        ..writeAsStringSync('of $flavor');

  ProcessResult build(String configuration) => Process.runSync(
    'bash',
    ['ios/scripts/copy-google-service.sh'],
    environment: {
      'SRCROOT': root.path,
      'CONFIGURATION': configuration,
      'BUILT_PRODUCTS_DIR': '${root.path}/built',
      'PRODUCT_NAME': 'Runner',
    },
  );

  test('each flavor gets its own file', () {
    addPlist('dev');
    addPlist('prod');

    expect(build('Debug-dev').exitCode, 0);
    expect(inApp.readAsStringSync(), 'of dev');
    expect(build('Release-prod').exitCode, 0);
    expect(inApp.readAsStringSync(), 'of prod');
  });

  test('dev goes on without it, and keeps none of an earlier build', () {
    inApp.writeAsStringSync('of prod');

    final result = build('Release-dev');

    expect(result.exitCode, 0);
    expect(result.stderr, contains('warning: no Firebase in this dev build'));
    expect(inApp.existsSync(), isFalse);
  });

  test('prod is not built without it', () {
    addPlist('dev');

    final result = build('Release-prod');

    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('error:'));
  });

  test('a build with no flavor is told', () {
    expect(build('Debug').exitCode, isNot(0));
  });
}
