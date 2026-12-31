// The differences kept on the phone, over the real database.

import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/data/contract/drift_contract_differences.dart';
import 'package:base_app/data/sources/database/app_database.dart';
import 'package:base_app/domain/contract/contract_difference.dart';
import 'package:base_app/domain/contract/contract_differences.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

ContractDifference _difference(String field, {String version = '1.0.0'}) =>
    ContractDifference(
      kind: DifferenceKind.missingField,
      place: 'GET /v1/me',
      field: field,
      contractVersion: version,
    );

void main() {
  late AppDatabase database;
  late List<String> reported;
  late DateTime now;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    reported = [];
    now = DateTime(2026, 12, 31, 9);
  });
  tearDown(() => database.close());

  /// The app started anew.
  DriftContractDifferences launch() => DriftContractDifferences(
    database: database,
    clock: () => now,
    report: (error, _, {reason}) => reported.add('$error'),
  );

  Future<List<SeenDifference>> kept() async {
    await pumpEventQueue();
    return launch().watch().first;
  }

  test('one seen again and again is told once a launch, and counted', () async {
    final first = launch();
    for (var i = 0; i < 50; i++) {
      first.note([_difference('name')]);
    }
    await pumpEventQueue();
    expect(reported, hasLength(1));
    expect(reported.single, contains('GET /v1/me · missingField · name'));

    now = now.add(const Duration(days: 1));
    launch().note([_difference('name')]);
    final seen = (await kept()).single;
    expect(reported, hasLength(2));
    expect(seen.launches, 2);
    expect(seen.firstSeenAt, DateTime(2026, 12, 31, 9));
    expect(seen.lastSeenAt, DateTime(2027, 1, 1, 9));
    expect(seen.difference, _difference('name'));
  });

  test('the one seen last comes first; another contract is another', () async {
    final differences = launch()..note([_difference('name')]);
    await pumpEventQueue();
    now = now.add(const Duration(minutes: 1));
    differences.note([_difference('name', version: '1.1.0')]);
    expect((await kept()).map((seen) => seen.difference.contractVersion), [
      '1.1.0',
      '1.0.0',
    ]);
  });

  test('once cleared it is empty, and tells again', () async {
    final differences = launch()..note([_difference('name')]);
    await pumpEventQueue();
    expect((await differences.clear()).isOk, isTrue);
    expect(await kept(), isEmpty);
    differences.note([_difference('name')]);
    expect(await kept(), hasLength(1));
    expect(reported, hasLength(2));
  });

  test('a phone that can keep nothing still reports it', () async {
    await database.customStatement('PRAGMA query_only = ON');
    launch().note([_difference('name')]);
    await pumpEventQueue();
    expect(reported, hasLength(1));
    expect((await launch().clear()).failureOrNull, isA<CacheFailure>());
  });
}
