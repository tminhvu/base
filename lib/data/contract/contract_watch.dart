// lib/data/contract/contract_watch.dart
//
// Has what the backend sends held to the contract, beside the app's use of it:
// nothing waits for it, and what goes wrong in it stays here.

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import '../../core/shared/utils/logger_helper.dart';
import '../../domain/contract/contract_difference.dart';
import '../../domain/contract/contract_differences.dart';
import 'contract.dart';
import 'contract_checker.dart';

class ContractWatch {
  /// [readContract] gives the asset `tool/contract/` makes. [differences] is
  /// asked for at each one found, as the first answers come before the database
  /// is there.
  ContractWatch({
    required Future<String> Function() readContract,
    required ContractDifferences Function() differences,
  }) : _readContract = readContract,
       _differences = differences;

  /// A list longer than this takes more than a frame to go through.
  static const int _longList = 50;

  final Future<String> Function() _readContract;
  final ContractDifferences Function() _differences;

  late final Future<ContractChecker> _checker = _readContract().then(
    (text) => ContractChecker(Contract.fromJson(jsonDecode(text) as Json)),
  );

  /// The backend answered [method] on [path] with [status] and [body], as it was
  /// decoded.
  void answered({
    required String method,
    required String path,
    required int status,
    required Object? body,
  }) => _look((checker) {
    Set<ContractDifference> check() =>
        checker.answer(method: method, path: path, status: status, body: body);
    final isLong = switch (body) {
      {'items': final List<dynamic> items} => items.length > _longList,
      _ => false,
    };
    return isLong ? Isolate.run(check) : check();
  });

  void _look(
    FutureOr<Set<ContractDifference>> Function(ContractChecker checker) check,
  ) => unawaited(() async {
    try {
      _differences().note(await check(await _checker));
      // Whatever it is: the app goes on as if it did not look.
      // ignore: avoid_catches_without_on_clauses
    } catch (error, stackTrace) {
      logger.e(
        '[ContractWatch] could not check an answer',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }());
}
