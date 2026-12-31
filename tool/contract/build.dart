// Writes what the app checks the backend against, from the YAML. Run it after
// each change of the contract; `contract_asset_test.dart` fails until it is.
//
//   dart run tool/contract/build.dart

import 'dart:io';

import 'contract_asset.dart';

void main() {
  final asset = contractAssetOf(File(contractSource).readAsStringSync());
  File(contractAsset)
    ..createSync(recursive: true)
    ..writeAsStringSync(asset);
  stdout.writeln('$contractAsset: ${asset.length ~/ 1024} KB');
}
