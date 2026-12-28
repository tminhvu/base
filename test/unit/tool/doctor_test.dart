import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/doctor.dart';

void main() {
  late Directory root;

  void write(String path, String content) {
    File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  /// A repo with nothing of the template left.
  void writeReadyApp() {
    write('pubspec.yaml', 'name: my_app\n');
    write(
      'android/app/build.gradle.kts',
      'applicationId = "com.acme.app"\n'
          'signingConfig = signingConfigs.getByName("release")\n',
    );
    write('lib/app/app_config.dart', "return 'https://api.acme.com';\n");
    write(
      'lib/core/constants/const_globals.dart',
      "const linkPrivacyPolicy = 'https://acme.com/privacy';\n",
    );
    write(
      'lib/core/remote_config/remote_config_manager.dart',
      "static const String _iosPrefix = 'app123_';\n",
    );
    for (final path in const [
      'android/app/src/dev/google-services.json',
      'android/app/src/prod/google-services.json',
      'ios/config/dev/GoogleService-Info.plist',
      'ios/config/prod/GoogleService-Info.plist',
    ]) {
      write(path, '{}');
    }
  }

  Set<String> ids() => findLeftovers(root).map((l) => l.id).toSet();

  setUp(() {
    root = Directory.systemTemp.createTempSync('doctor_test');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test('an app with nothing of the template left has no leftovers', () {
    writeReadyApp();

    expect(findLeftovers(root), isEmpty);
  });

  test('template names, ids, URLs and the prefix are reported', () {
    writeReadyApp();
    write('pubspec.yaml', 'name: base_app\n');
    write(
      'android/app/build.gradle.kts',
      'applicationId = "com.example.base_app"\n'
          'signingConfig = signingConfigs.getByName("debug")\n',
    );
    write('lib/app/app_config.dart', "return 'https://api.example.com';\n");
    write(
      'lib/core/remote_config/remote_config_manager.dart',
      "static const String _iosPrefix = 'app000_';\n",
    );

    expect(ids(), {
      'template-name',
      'template-id',
      'debug-signing',
      'placeholder-url',
      'rc-prefix',
    });
  });

  test('each missing Firebase file is reported', () {
    writeReadyApp();
    File('${root.path}/ios/config/prod/GoogleService-Info.plist').deleteSync();

    final leftovers = findLeftovers(root);

    expect(leftovers.single.id, 'firebase-config');
    expect(leftovers.single.where, 'ios/config/prod/GoogleService-Info.plist');
  });

  test('the sample feature is reported while it is there', () {
    writeReadyApp();
    write('lib/features/sample/domain/sample_repository.dart', '');

    expect(ids(), {'sample-feature'});
  });

  test('a TODO(human) is reported with its file, line and note', () {
    writeReadyApp();
    write(
      'lib/app.dart',
      'void main() {\n'
          '  // TODO(human): set the design size\n'
          '}\n',
    );

    final leftover = findLeftovers(root).single;

    expect(leftover.id, 'todo-human');
    expect(leftover.where, 'lib/app.dart:2');
    expect(leftover.what, 'set the design size');
  });
}
