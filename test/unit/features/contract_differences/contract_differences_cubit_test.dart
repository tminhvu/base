import 'dart:async';
import 'dart:ui';

import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/core/exceptions/result.dart';
import 'package:base_app/domain/contract/contract_difference.dart';
import 'package:base_app/domain/contract/contract_differences.dart';
import 'package:base_app/features/contract_differences/presentation/cubit/contract_differences_cubit.dart';
import 'package:base_app/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _Differences implements ContractDifferences {
  final seen = StreamController<List<SeenDifference>>();
  Result<void> cleared = const Ok<void>(null);

  @override
  void note(Iterable<ContractDifference> differences) {}

  @override
  Stream<List<SeenDifference>> watch() => seen.stream;

  @override
  Future<Result<void>> clear() async {
    if (cleared.isOk) seen.add(const []);
    return cleared;
  }
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  late _Differences differences;
  late ContractDifferencesCubit cubit;
  final one = SeenDifference(
    difference: const ContractDifference(
      kind: DifferenceKind.missingEndpoint,
      place: 'GET /v1/orders',
      contractVersion: '1.0.0',
    ),
    firstSeenAt: DateTime(2026, 12, 31),
    lastSeenAt: DateTime(2026, 12, 31),
    launches: 1,
  );

  setUp(() {
    differences = _Differences();
    cubit = ContractDifferencesCubit(differences);
  });
  tearDown(() => cubit.close());

  test('follows what is seen, until it is cleared', () async {
    expect(cubit.state.seen, isNull);
    differences.seen.add([one]);
    await pumpEventQueue();
    expect(cubit.state.seen, [one]);

    await cubit.clear();
    await pumpEventQueue();

    expect(cubit.state.seen, isEmpty);
  });

  test('a read or a clear that fails says so, and keeps the list', () async {
    differences.seen
      ..add([one])
      ..addError(const CacheFailure('gone'));
    await pumpEventQueue();
    expect(cubit.state.error, en.error_generic);
    expect(cubit.state.seen, [one]);

    differences.seen.add([one]);
    await pumpEventQueue();
    expect(cubit.state.error, isNull);

    differences.cleared = const Err(CacheFailure('gone'));
    await cubit.clear();
    expect(cubit.state.error, en.error_generic);
  });
}
