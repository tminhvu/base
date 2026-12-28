import 'dart:async';
import 'dart:ui';

import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/data/sources/base_api.dart';
import 'package:base_app/data/sources/fake/fake_backend.dart';
import 'package:base_app/features/sample/data/sample_fakes.dart';
import 'package:base_app/features/sample/data/sample_repository_impl.dart';
import 'package:base_app/features/sample/domain/sample_item.dart';
import 'package:base_app/features/sample/presentation/cubit/sample_cubit.dart';
import 'package:base_app/features/sample/presentation/cubit/sample_state.dart';
import 'package:base_app/l10n/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_http_adapter.dart';

/// The real repository on a real Dio; only the network is fake.
SampleRepositoryImpl _repositoryAnswering(
  FutureOr<ResponseBody> Function(RequestOptions options) handler,
) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = FakeHttpAdapter(handler);
  return SampleRepositoryImpl(api: BaseApi(dio));
}

SampleCubit _cubitAnswering(
  FutureOr<ResponseBody> Function(RequestOptions options) handler,
) {
  final cubit = SampleCubit(_repositoryAnswering(handler));
  addTearDown(cubit.close);
  return cubit;
}

void main() {
  // With no router registered, the cubit's texts are the English ones.
  final en = lookupAppLocalizations(const Locale('en'));
  const items = [
    {'id': 1, 'name': 'First'},
    {'id': 2, 'name': 'Second'},
  ];

  test('load puts the items in the state', () async {
    final cubit = _cubitAnswering((_) => jsonResponse(items));

    await cubit.load();

    expect(cubit.state.items, const [
      SampleItem(id: 1, name: 'First'),
      SampleItem(id: 2, name: 'Second'),
    ]);
    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.error, isNull);
  });

  test('a failed load shows the text of the failure kind', () async {
    final cubit = _cubitAnswering(
      (_) => jsonResponse({'message': 'Quota reached'}, status: 503),
    );

    await cubit.load();

    expect(cubit.state.error, en.error_try_later);
    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.items, isEmpty);
  });

  test('a cancelled request stops loading and shows no error', () async {
    final cubit = _cubitAnswering(
      (options) => throw DioException.requestCancelled(
        requestOptions: options,
        reason: 'user left',
      ),
    );

    await cubit.load();

    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.error, isNull);
  });

  test('a new load clears the error of the last one', () async {
    var calls = 0;
    final cubit = _cubitAnswering(
      (_) => ++calls == 1
          ? jsonResponse({'message': 'Busy'}, status: 503)
          : jsonResponse(items),
    );
    await cubit.load();
    expect(cubit.state.error, en.error_try_later);
    final states = <SampleState>[];
    final subscription = cubit.stream.listen(states.add);

    await cubit.load();
    await subscription.cancel();

    expect(states.first.isLoading, isTrue);
    expect(states.first.error, isNull);
    expect(cubit.state.items, hasLength(2));
  });

  test('an item of the wrong shape is a ParseFailure naming its key', () async {
    final repository = _repositoryAnswering(
      (_) => jsonResponse([
        {'id': 1},
      ]),
    );

    final failure = (await repository.fetchItems()).failureOrNull;

    expect(failure, isA<ParseFailure>());
    expect(failure?.message, startsWith('SampleItemModel.name'));
  });

  test('the fake answers decode through the real API and model', () async {
    // Keeps the fakes honest: a model change that the fakes miss fails here.
    final backend = FakeBackend(
      config: const FakeBackendConfig(delay: Duration.zero),
    );
    registerSampleFakes(backend);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = backend;

    final result = await SampleRepositoryImpl(api: BaseApi(dio)).fetchItems();

    expect(result.failureOrNull, isNull);
    expect(result.valueOrNull, isNotEmpty);
  });
}
