import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/core/exceptions/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const failure = ServerFailure('boom', statusCode: 500);

  test('Ok exposes its value', () {
    const Result<int> result = Ok(1);
    expect(result.isOk, isTrue);
    expect(result.valueOrNull, 1);
    expect(result.failureOrNull, isNull);
  });

  test('Err exposes its failure', () {
    const Result<int> result = Err(failure);
    expect(result.isErr, isTrue);
    expect(result.valueOrNull, isNull);
    expect(result.failureOrNull, failure);
  });

  test('map transforms Ok and passes Err through', () {
    expect(const Ok(2).map((v) => v * 2), const Ok(4));
    expect(const Err<int>(failure).map((v) => v * 2), const Err<int>(failure));
  });

  test('fold collapses both branches', () {
    expect(const Ok(3).fold((v) => 'ok $v', (f) => f.message), 'ok 3');
    expect(
      const Err<int>(failure).fold((v) => 'ok $v', (f) => f.message),
      'boom',
    );
  });

  test('Failure.toString carries message and code in any build mode', () {
    expect(
      const ServerFailure('x', errorCode: 'e1').toString(),
      'ServerFailure(x, code: e1)',
    );
  });
}
