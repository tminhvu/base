// lib/data/sources/database/tables/contract_differences_table.dart

import 'package:drift/drift.dart';

/// Where the backend was different from the contract, one row for each way.
@DataClassName('ContractDifferenceRow')
class ContractDifferences extends Table {
  /// `DifferenceKind`, by name.
  TextColumn get kind => text()();
  TextColumn get place => text()();
  TextColumn get field => text()();

  /// Empty for none, as a part of the key is never null.
  TextColumn get detail => text()();
  TextColumn get contractVersion => text()();

  DateTimeColumn get firstSeenAt => dateTime()();
  DateTimeColumn get lastSeenAt => dateTime()();

  /// How many launches of the app it was seen in.
  IntColumn get launches => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {
    kind,
    place,
    field,
    detail,
    contractVersion,
  };
}
