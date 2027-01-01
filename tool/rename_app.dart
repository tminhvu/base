// tool/rename_app.dart
//
// One-shot rename of the template into a real app. Run from the repo root:
//
//   dart run tool/rename_app.dart \
//     --package my_app \
//     --name "My App" \
//     --android-id com.company.myapp \
//     --ios-id com.company.myapp \
//     [--rc-prefix app123_]
//
// Replaces the template identities everywhere they are baked in:
//   - pubspec `name:` + `package:base_app/` imports under test/ and tool/
//   - Android namespace / applicationId / MainActivity package + folder,
//     flavor `app_name` resValues
//   - iOS PRODUCT_BUNDLE_IDENTIFIER (xcconfigs + pbxproj) and display names
//   - `appName`, store URL, arb `app_name`, `api.openapi.yaml` title, `CHANGELOG.md`
//   - optional: Remote Config key prefix
//
// Idempotency: it rewrites the TEMPLATE values, so run it once on a fresh
// copy. Review `git diff` afterwards.
// ignore_for_file: avoid_print

import 'dart:io';

const _oldPackage = 'base_app';
const _oldName = 'Base App';
const _oldAndroidId = 'com.example.base_app';
const _oldIosId = 'com.example.baseApp';

void main(List<String> argv) {
  final args = _parseArgs(argv);
  final package = args['package'];
  final name = args['name'];
  final androidId = args['android-id'];
  final iosId = args['ios-id'];
  if (package == null || name == null || androidId == null || iosId == null) {
    print(
      'Usage: dart run tool/rename_app.dart --package <snake_case> '
      '--name "<Display Name>" --android-id <reverse.dns> --ios-id <reverse.dns> '
      '[--rc-prefix <prefix_>]',
    );
    exit(64);
  }
  if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(package)) {
    stderr.writeln('--package must be snake_case: $package');
    exit(64);
  }
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Run from the repository root.');
    exit(66);
  }

  // ---- Dart / pubspec ----
  _replaceIn('pubspec.yaml', {
    'name: $_oldPackage': 'name: $package',
    'description: "Base App — UI-free Flutter foundation template."':
        'description: "${_escapeJson(name)}"',
  });
  for (final dir in ['test', 'tool']) {
    for (final file in _dartFiles(dir)) {
      if (file.path.endsWith('rename_app.dart')) continue;
      _replaceIn(file.path, {'package:$_oldPackage/': 'package:$package/'});
    }
  }
  _replaceIn('lib/core/constants/const_globals.dart', {
    "'$_oldName'": "'${_escapeDart(name)}'",
    'id=$_oldAndroidId': 'id=$androidId',
  });
  for (final arb in Directory(
    'lib/l10n',
  ).listSync().whereType<File>().where((f) => f.path.endsWith('.arb'))) {
    _replaceIn(arb.path, {
      '"app_name": "$_oldName"': '"app_name": "${_escapeJson(name)}"',
    });
  }

  _replaceIn('api.openapi.yaml', {
    'title: $_oldName API': 'title: "${_escapeJson(name)} API"',
  });
  _replaceIn('CHANGELOG.md', {'**$_oldName**': '**$name**'});

  // ---- Android ----
  _replaceIn('android/app/build.gradle.kts', {
    'namespace = "$_oldAndroidId"': 'namespace = "$androidId"',
    'applicationId = "$_oldAndroidId"': 'applicationId = "$androidId"',
    'value = "(DEV) $_oldName"': 'value = "(DEV) ${_escapeKotlin(name)}"',
    'value = "$_oldName"': 'value = "${_escapeKotlin(name)}"',
  });
  _moveMainActivity(androidId);

  // ---- iOS ----
  for (final file
      in Directory('ios/Flutter').listSync().whereType<File>().where(
        (f) => RegExp(r'-(dev|prod)\.xcconfig$').hasMatch(f.path),
      )) {
    _replaceIn(file.path, {
      'PRODUCT_BUNDLE_IDENTIFIER=$_oldIosId':
          'PRODUCT_BUNDLE_IDENTIFIER=$iosId',
      '(DEV) $_oldName': '(DEV) $name',
      'BUNDLE_NAME=$_oldName': 'BUNDLE_NAME=$name',
      'BUNDLE_DISPLAY_NAME=$_oldName': 'BUNDLE_DISPLAY_NAME=$name',
    });
  }
  _replaceIn('ios/Runner.xcodeproj/project.pbxproj', {
    'PRODUCT_BUNDLE_IDENTIFIER = $_oldIosId':
        'PRODUCT_BUNDLE_IDENTIFIER = $iosId',
  });

  // ---- Optional ----
  final rcPrefix = args['rc-prefix'];
  if (rcPrefix != null) {
    _replaceIn('lib/core/remote_config/remote_config_manager.dart', {
      "_iosPrefix = 'app000_'": "_iosPrefix = '$rcPrefix'",
      "_androidPrefix = 'app000_'": "_androidPrefix = '$rcPrefix'",
    });
  }

  print('\nDone. Next:');
  print('  flutter pub get');
  print('  dart run build_runner build --delete-conflicting-outputs');
  print('  git diff   # review');
}

Map<String, String> _parseArgs(List<String> argv) {
  final out = <String, String>{};
  for (var i = 0; i < argv.length; i++) {
    final arg = argv[i];
    if (!arg.startsWith('--')) continue;
    final eq = arg.indexOf('=');
    if (eq > 0) {
      out[arg.substring(2, eq)] = arg.substring(eq + 1);
    } else if (i + 1 < argv.length) {
      out[arg.substring(2)] = argv[++i];
    }
  }
  return out;
}

Iterable<File> _dartFiles(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return const [];
  return d
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
}

void _replaceIn(String path, Map<String, String> replacements) {
  final file = File(path);
  if (!file.existsSync()) {
    print('  skip (missing): $path');
    return;
  }
  var content = file.readAsStringSync();
  var changed = false;
  replacements.forEach((from, to) {
    if (content.contains(from)) {
      content = content.replaceAll(from, to);
      changed = true;
    }
  });
  if (changed) {
    file.writeAsStringSync(content);
    print('  updated: $path');
  }
}

void _moveMainActivity(String androidId) {
  final oldDir = Directory(
    'android/app/src/main/kotlin/${_oldAndroidId.replaceAll('.', '/')}',
  );
  final oldFile = File('${oldDir.path}/MainActivity.kt');
  if (!oldFile.existsSync()) {
    print('  skip (missing): ${oldFile.path}');
    return;
  }
  final newDir = Directory(
    'android/app/src/main/kotlin/${androidId.replaceAll('.', '/')}',
  )..createSync(recursive: true);
  final content = oldFile.readAsStringSync().replaceFirst(
    'package $_oldAndroidId',
    'package $androidId',
  );
  File('${newDir.path}/MainActivity.kt').writeAsStringSync(content);
  if (oldDir.absolute.path != newDir.absolute.path) {
    oldFile.deleteSync();
    // Remove now-empty parent folders up to kotlin/.
    var dir = oldDir;
    while (dir.path.contains('kotlin/') &&
        dir.existsSync() &&
        dir.listSync().isEmpty) {
      dir.deleteSync();
      dir = dir.parent;
    }
  }
  print('  moved: MainActivity.kt → ${newDir.path}');
}

String _escapeDart(String s) =>
    s.replaceAll(r'\', r'\\').replaceAll("'", r"\'");

String _escapeJson(String s) =>
    s.replaceAll(r'\', r'\\').replaceAll('"', r'\"');

String _escapeKotlin(String s) =>
    s.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll(r'$', r'\$');
