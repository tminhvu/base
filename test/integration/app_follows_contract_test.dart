// The app keeps to `api.openapi.yaml`, whatever features it has: each endpoint
// it asks is an operation there, and each fake answer is one the real backend
// could give.
import 'dart:io';

import 'package:base_app/app/di/di.dart';
import 'package:base_app/core/enum/env_enum.dart';
import 'package:base_app/data/sources/fake/fake_backend.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaml/yaml.dart';

import '../../tool/contract/contract_asset.dart';
import '../support/contract/watched_contract.dart';

void main() {
  final paths =
      (loadYaml(File(contractSource).readAsStringSync()) as YamlMap)['paths']
          as YamlMap? ??
      YamlMap();

  /// The operation of `METHOD /path`, with ids in it or names for them; null
  /// for one the YAML does not have.
  YamlMap? operationOf(String endpoint) {
    final [method, path] = endpoint.split(' ');
    for (final MapEntry(:key, :value) in paths.entries) {
      final pattern = '$key'.replaceAll(RegExp(r'\{\w+\}'), '[^/]+');
      if (!RegExp('^$pattern\$').hasMatch(path)) continue;
      return (value as YamlMap)[method.toLowerCase()] as YamlMap?;
    }
    return null;
  }

  test('every endpoint of BaseApi is an operation of the YAML', () {
    final source = File('lib/data/sources/base_api.dart').readAsLinesSync();
    final endpoint = RegExp(r"^\s*@(GET|POST|PUT|PATCH|DELETE)\('([^']+)'\)");
    final asked = [
      for (final line in source)
        if (endpoint.firstMatch(line) case final match?)
          '${match[1]} ${match[2]}',
    ];

    expect(
      [
        for (final one in asked)
          if (operationOf(one) == null) one,
      ],
      isEmpty,
      reason: 'Write it in $contractSource first',
    );
  });

  test('every fake answer follows the YAML', () async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(getIt.reset);
    await configDependencies(
      env: Env.dev,
      baseUrl: 'https://api.test',
      useFakeBackend: true,
    );
    final backend = getIt<FakeBackend>()
      ..config.value = const FakeBackendConfig(delay: Duration.zero);
    final contract = WatchedContract.ofApp();

    for (final endpoint in backend.endpoints) {
      final [method, path] = endpoint.split(' ');
      final operation = operationOf(endpoint);
      expect(operation, isNotNull, reason: '$endpoint is not in the YAML');
      // What a write sends is its example there.
      final sent = [
        'requestBody',
        'content',
        'application/json',
        'example',
      ].fold<Object?>(operation, (node, key) => (node as YamlMap?)?[key]);
      final response = await getIt<Dio>().request<dynamic>(
        path,
        data: sent == null
            ? null
            : {
                for (final MapEntry(:key, :value) in (sent as YamlMap).entries)
                  '$key': value,
              },
        options: Options(method: method),
      );
      contract.checker.answered(
        method: method,
        path: path,
        status: response.statusCode!,
        body: response.data,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(contract.said, isEmpty);
  });
}
