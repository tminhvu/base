// lib/data/sources/database/app_database.dart
//
// Local SQLite database via drift. Generate code with:
//   dart run build_runner build --delete-conflicting-outputs
//
// Adding a new table:
//   1. Define the Table class under `database/tables/<name>_table.dart`.
//   2. Import it here and list it in `@DriftDatabase(tables: [...])`.
//   3. Bump `schemaVersion` and add a matching `if (from < N)` step inside
//      `onUpgrade` — steps are CUMULATIVE (a v1 install upgrading to v4 runs
//      every step), so never gate on `to == N`, and always `await`.
//   4. Re-run build_runner.
//
// Resolve the database anywhere via `getIt<AppDatabase>()` — registered in
// `lib/app/di/di.dart`. Keep query/DAO logic in `data/` (or the feature's
// `data/`), never in presentation.
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables/contract_differences_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [ContractDifferences])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Test-only constructor — pass a `NativeDatabase.memory()` (or any
  /// [QueryExecutor]) so repository tests can spin up an isolated in-memory
  /// SQLite without going through `getApplicationSupportDirectory()`.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // EXAMPLE — v1 → v2: add the Items table.
      // if (from < 2) {
      //   await m.createTable(items);
      // }
    },
  );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationSupportDirectory();
    final file = File(p.join(dbFolder.path, 'app_database.db'));
    return NativeDatabase.createInBackground(file);
  });
}
