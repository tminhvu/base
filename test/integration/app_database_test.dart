// The real drift database on a real SQLite engine, in memory.
import 'package:base_app/data/sources/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
  });

  test('the database opens and runs a query', () async {
    final row = await database.customSelect('SELECT 1 + 1 AS sum').getSingle();

    expect(row.read<int>('sum'), 2);
  });

  test('a new database is at the schema version of the code', () async {
    final row = await database.customSelect('PRAGMA user_version').getSingle();

    expect(row.read<int>('user_version'), database.schemaVersion);
  });
}
