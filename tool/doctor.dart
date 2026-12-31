// tool/doctor.dart
//
// Lists what in this repo is still the template's and not the app's. Run
// from the repo root, after `tool/rename_app.dart`:
//
//   dart run tool/doctor.dart
//
// It prints nothing and exits 0 when the app is ready; otherwise it prints
// one line per leftover and exits 1.
// ignore_for_file: avoid_print

import 'dart:io';

void main() {
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Run from the repository root.');
    exit(66);
  }
  final leftovers = findLeftovers(Directory.current);
  leftovers.forEach(print);
  exit(leftovers.isEmpty ? 0 : 1);
}

const _noFirebaseInDev = 'missing; the dev app runs without Firebase';
const _prodFails = 'missing; prod builds fail';

/// One thing that is still the template's.
class Leftover {
  const Leftover(this.id, this.where, this.what);

  /// Stable name of the check, e.g. `firebase-config`.
  final String id;

  /// The file (and line) to look at.
  final String where;

  final String what;

  @override
  String toString() => '[$id] $where: $what';
}

/// Every leftover in the repo at [root].
List<Leftover> findLeftovers(Directory root) {
  String? read(String path) {
    final file = File('${root.path}/$path');
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  final found = <Leftover>[];

  void whenContains(String path, String needle, String id, String what) {
    if (read(path)?.contains(needle) ?? false) {
      found.add(Leftover(id, path, what));
    }
  }

  whenContains(
    'pubspec.yaml',
    'name: base_app',
    'template-name',
    'the package is still `base_app`: run tool/rename_app.dart',
  );
  whenContains(
    'android/app/build.gradle.kts',
    'com.example.base_app',
    'template-id',
    'the Android id is still the template one: run tool/rename_app.dart',
  );
  whenContains(
    'android/app/build.gradle.kts',
    'signingConfig = signingConfigs.getByName("debug")',
    'debug-signing',
    'release builds are signed with the debug key',
  );
  whenContains(
    'lib/app/app_config.dart',
    'example.com',
    'placeholder-url',
    'the API base URLs are placeholders',
  );
  whenContains(
    'lib/core/constants/const_globals.dart',
    'example.com',
    'placeholder-url',
    'the privacy policy URL is a placeholder',
  );
  whenContains(
    'lib/core/constants/const_globals.dart',
    'id0000000000',
    'placeholder-url',
    'the App Store URL is a placeholder',
  );
  whenContains(
    'lib/core/remote_config/remote_config_manager.dart',
    "'app000_'",
    'rc-prefix',
    'the Remote Config key prefix is still `app000_`',
  );

  whenContains(
    'api.openapi.yaml',
    'example.com',
    'placeholder-url',
    'the server addresses are placeholders',
  );
  whenContains(
    'api.openapi.yaml',
    '/v1/sample-items',
    'sample-operations',
    'the example operations are still in the YAML',
  );

  const firebaseFiles = {
    'android/app/src/dev/google-services.json': _noFirebaseInDev,
    'android/app/src/prod/google-services.json': _prodFails,
    'ios/config/dev/GoogleService-Info.plist': _noFirebaseInDev,
    'ios/config/prod/GoogleService-Info.plist': _prodFails,
  };
  firebaseFiles.forEach((path, what) {
    if (!File('${root.path}/$path').existsSync()) {
      found.add(Leftover('firebase-config', path, what));
    }
  });

  if (Directory('${root.path}/lib/features/sample').existsSync()) {
    found.add(
      const Leftover(
        'sample-feature',
        'lib/features/sample',
        'the example feature is still here; its '
            'domain/sample_repository.dart lists what to delete',
      ),
    );
  }

  found.addAll(_todoHuman(root));
  return found;
}

/// Every `TODO(human)` in the app's own sources.
List<Leftover> _todoHuman(Directory root) {
  final found = <Leftover>[];
  final sources = [
    for (final dir in const ['lib', 'android/app', 'ios/Runner'])
      if (Directory('${root.path}/$dir').existsSync())
        ...Directory('${root.path}/$dir')
            .listSync(recursive: true)
            .whereType<File>()
            .where(
              (f) => RegExp(
                r'\.(dart|kts|swift|plist|xml|xcprivacy)$',
              ).hasMatch(f.path),
            ),
  ]..sort((a, b) => a.path.compareTo(b.path));

  for (final file in sources) {
    final lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final at = lines[i].indexOf('TODO(human)');
      if (at < 0) continue;
      final path = file.path.substring(root.path.length + 1);
      final note = lines[i]
          .substring(at + 'TODO(human)'.length)
          .replaceFirst(RegExp(r'^[:\s]+'), '');
      found.add(Leftover('todo-human', '$path:${i + 1}', note));
    }
  }
  return found;
}
