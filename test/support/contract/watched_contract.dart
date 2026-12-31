// The app's own check of the backend against a YAML, in a test's hands.
import 'dart:io';

import 'package:base_app/core/exceptions/result.dart';
import 'package:base_app/data/contract/contract_watch.dart';
import 'package:base_app/domain/contract/contract_difference.dart';
import 'package:base_app/domain/contract/contract_differences.dart';

import '../../../tool/contract/contract_asset.dart';

/// The YAML of the tests, which stays the same when the app's own changes.
const String fixtureYaml = 'test/support/contract/fixture.openapi.yaml';

/// Remembers what was found.
class WatchedContract implements ContractDifferences {
  /// Checks by [fixtureYaml], or by the app's own YAML.
  WatchedContract.fixture() : _yaml = fixtureYaml;
  WatchedContract.ofApp() : _yaml = contractSource;

  final String _yaml;
  final Set<ContractDifference> found = {};

  late final ContractWatch checker = ContractWatch(
    readContract: () async => contractAssetOf(File(_yaml).readAsStringSync()),
    differences: () => this,
  );

  /// Every difference in words, without the version.
  List<String> get said => [
    for (final ContractDifference(:kind, :place, :field, :detail) in found)
      [place, kind.name, if (field.isNotEmpty) field, ?detail].join(' · '),
  ];

  @override
  void note(Iterable<ContractDifference> differences) =>
      found.addAll(differences);

  @override
  Stream<List<SeenDifference>> watch() => const Stream.empty();

  @override
  Future<Result<void>> clear() async => const Ok<void>(null);
}
