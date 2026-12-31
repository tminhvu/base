// lib/data/contract/drift_contract_differences.dart

import 'dart:async';

import 'package:drift/drift.dart';

import '../../core/exceptions/error_text.dart';
import '../../core/exceptions/failure.dart';
import '../../core/exceptions/result.dart';
import '../../core/shared/utils/crash_reporter.dart' as crash;
import '../../core/shared/utils/logger_helper.dart';
import '../../domain/contract/contract_difference.dart';
import '../../domain/contract/contract_differences.dart';
import '../sources/database/app_database.dart';
import 'contract_difference_exception.dart';

/// Writes each difference to the log, sends it to Crashlytics and keeps it on
/// the phone, once a launch: a list of 50 with the same new value is one.
class DriftContractDifferences implements ContractDifferences {
  DriftContractDifferences({
    required AppDatabase database,
    DateTime Function() clock = DateTime.now,
    void Function(Object error, StackTrace stack, {String? reason}) report =
        crash.reportNonFatal,
  }) : _db = database,
       _clock = clock,
       _report = report;

  final AppDatabase _db;
  final DateTime Function() _clock;
  final void Function(Object error, StackTrace stack, {String? reason}) _report;

  final Set<ContractDifference> _told = {};

  @override
  void note(Iterable<ContractDifference> differences) {
    for (final difference in differences) {
      if (!_told.add(difference)) continue;
      final exception = ContractDifferenceException(difference);
      logger.w('[contract] $exception');
      _report(exception, StackTrace.current, reason: '$difference');
      unawaited(_tryToKeep(difference));
    }
  }

  Future<void> _tryToKeep(ContractDifference difference) async {
    try {
      await _keep(difference);
    } on Object catch (error, stackTrace) {
      logger.e(
        '[contract] a difference was not kept',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _keep(ContractDifference difference) {
    final now = _clock();
    return _db
        .into(_db.contractDifferences)
        .insert(
          ContractDifferencesCompanion.insert(
            kind: difference.kind.name,
            place: difference.place,
            field: difference.field,
            detail: difference.detail ?? '',
            contractVersion: difference.contractVersion,
            firstSeenAt: now,
            lastSeenAt: now,
          ),
          onConflict: DoUpdate(
            (old) => ContractDifferencesCompanion.custom(
              lastSeenAt: Constant(now),
              launches: old.launches + const Constant(1),
            ),
          ),
        );
  }

  @override
  Stream<List<SeenDifference>> watch() =>
      (_db.select(_db.contractDifferences)
            ..orderBy([(row) => OrderingTerm.desc(row.lastSeenAt)]))
          .watch()
          .map((rows) => [for (final row in rows) ?_seenOf(row)])
          .transform(
            StreamTransformer.fromHandlers(
              handleError: (error, stackTrace, sink) => sink.addError(
                _failureOf('Could not read them', error, stackTrace),
                stackTrace,
              ),
            ),
          );

  @override
  Future<Result<void>> clear() async {
    try {
      await _db.delete(_db.contractDifferences).go();
      // Told again when they are seen again.
      _told.clear();
      return const Ok<void>(null);
    } on Object catch (error, stackTrace) {
      return Err(_failureOf('Could not forget them', error, stackTrace));
    }
  }

  static CacheFailure _failureOf(
    String what,
    Object error,
    StackTrace stackTrace,
  ) => CacheFailure(
    'Contract differences: $what: ${errorText(error)}',
    stackTrace: stackTrace,
  );

  /// Null for a kind of another build.
  static SeenDifference? _seenOf(ContractDifferenceRow row) {
    final kind = DifferenceKind.values.asNameMap()[row.kind];
    if (kind == null) return null;
    return SeenDifference(
      difference: ContractDifference(
        kind: kind,
        place: row.place,
        field: row.field,
        detail: row.detail.isEmpty ? null : row.detail,
        contractVersion: row.contractVersion,
      ),
      firstSeenAt: row.firstSeenAt,
      lastSeenAt: row.lastSeenAt,
      launches: row.launches,
    );
  }
}
