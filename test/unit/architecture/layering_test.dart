// The layer rules of CLAUDE.md, checked by a machine: a broken rule fails
// `flutter test` with the file and the import that broke it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Folders under `lib/features/` that every feature may import.
const _sharedFeatureFolders = {'cubit', 'common', 'widgets'};

/// The layers under the features.
const _belowFeatures = ['lib/core/', 'lib/domain/', 'lib/data/'];

/// What a `domain/` folder must not import: it is pure Dart, and `data/`
/// depends on it.
const _notInDomain = [
  'lib/data/',
  'package:flutter/',
  'package:flutter_',
  'package:dio/',
  'package:retrofit/',
  'package:firebase_',
  'package:cloud_firestore/',
  'dart:ui',
];

final _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

String _packageName() {
  final match = RegExp(
    r'^name:\s*(\S+)',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync());
  return match!.group(1)!;
}

/// Every hand-written Dart file under `lib/`, as a posix path from the root.
List<String> _libFiles() {
  return Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .map((f) => p.posix.joinAll(p.split(f.path)))
      .where((path) => path.endsWith('.dart'))
      .where((path) => !RegExp(r'\.(g|gr|freezed|gen)\.dart$').hasMatch(path))
      .toList()
    ..sort();
}

/// What [file] imports: a `lib/...` path for the app's own files, the URI as
/// written for everything else.
List<String> _imports(String file, String package) {
  final source = File(file).readAsStringSync();
  return [
    for (final match in _directive.allMatches(source))
      _resolve(file, match.group(1)!, package),
  ];
}

String _resolve(String file, String uri, String package) {
  if (uri.startsWith('package:$package/')) {
    return 'lib/${uri.substring('package:$package/'.length)}';
  }
  if (uri.startsWith('dart:') || uri.startsWith('package:')) {
    return uri;
  }
  return p.posix.normalize(p.posix.join(p.posix.dirname(file), uri));
}

/// `sample` for `lib/features/sample/...`; null outside `lib/features/`.
String? _featureOf(String path) {
  final parts = p.posix.split(path);
  if (parts.length < 4 || parts[0] != 'lib' || parts[1] != 'features') {
    return null;
  }
  return parts[2];
}

void main() {
  final package = _packageName();
  final files = _libFiles();

  test('core/, domain/ and data/ never import a feature', () {
    final broken = [
      for (final file in files)
        if (_belowFeatures.any(file.startsWith))
          for (final target in _imports(file, package))
            if (target.startsWith('lib/features/')) '$file → $target',
    ];

    expect(broken, isEmpty);
  });

  test('a feature never imports another feature', () {
    final broken = <String>[];
    for (final file in files) {
      final feature = _featureOf(file);
      if (feature == null) continue;
      for (final target in _imports(file, package)) {
        final other = _featureOf(target);
        if (other == null || other == feature) continue;
        if (_sharedFeatureFolders.contains(other)) continue;
        broken.add('$file → $target');
      }
    }

    expect(broken, isEmpty);
  });

  test('domain/ is pure Dart, and knows no source of data', () {
    final broken = [
      for (final file in files)
        if (file.contains('/domain/'))
          for (final target in _imports(file, package))
            if (_notInDomain.any(target.startsWith)) '$file → $target',
    ];

    expect(broken, isEmpty);
  });
}
