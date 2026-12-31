import 'dart:async';
import 'dart:ui';

import 'package:base_app/core/exceptions/failure.dart';
import 'package:base_app/data/sources/base_api.dart';
import 'package:base_app/data/sources/fake/fake_backend.dart';
import 'package:base_app/domain/time/offset_time.dart';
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

const _time = '2026-12-30T21:04:00+07:00';

Map<String, Object?> _itemJson(String name) => {
  'id': 'id-$name',
  'name': name,
  'createdAt': _time,
};

ResponseBody _page(List<String> names, {String? nextCursor}) => jsonResponse({
  'items': [for (final name in names) _itemJson(name)],
  'nextCursor': nextCursor,
});

void main() {
  // With no router registered, the cubit's texts are the English ones.
  final en = lookupAppLocalizations(const Locale('en'));

  test('load puts the items in the state', () async {
    final cubit = _cubitAnswering((_) => _page(['First', 'Second']));

    await cubit.load();

    expect(cubit.state.items, [
      for (final name in ['First', 'Second'])
        SampleItem(
          id: 'id-$name',
          name: name,
          createdAt: OffsetTime.parse(_time),
        ),
    ]);
    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.error, isNull);
  });

  test('loadMore adds the next page, and stops after the last', () async {
    final cursors = <Object?>[];
    final cubit = _cubitAnswering((options) {
      final cursor = options.queryParameters['cursor'];
      cursors.add(cursor);
      return cursor == null
          ? _page(['First'], nextCursor: 'two')
          : _page(['Second']);
    });

    await cubit.load();
    expect(cubit.state.hasMore, isTrue);
    await cubit.loadMore();
    await cubit.loadMore();

    expect(cursors, [null, 'two']);
    expect(cubit.state.items.map((item) => item.name), ['First', 'Second']);
    expect(cubit.state.hasMore, isFalse);
  });

  test('a page that fails leaves the ones before, to try again', () async {
    var calls = 0;
    final cubit = _cubitAnswering(
      (_) => switch (++calls) {
        1 => _page(['First'], nextCursor: 'two'),
        2 => jsonResponse({'code': 'unavailable', 'message': ''}, status: 503),
        _ => _page(['Second']),
      },
    );
    await cubit.load();

    await cubit.loadMore();
    expect(cubit.state.error, en.error_try_later);
    expect(cubit.state.items, hasLength(1));

    await cubit.loadMore();
    expect(cubit.state.error, isNull);
    expect(cubit.state.items, hasLength(2));
  });

  test('a new load starts the list over', () async {
    final cubit = _cubitAnswering((_) => _page(['First'], nextCursor: 'two'));
    await cubit.load();
    await cubit.loadMore();
    expect(cubit.state.items, hasLength(2));

    await cubit.load();

    expect(cubit.state.items, hasLength(1));
  });

  test('a failed load shows the text of the failure kind', () async {
    final cubit = _cubitAnswering(
      (_) => jsonResponse({'code': 'unavailable', 'message': ''}, status: 503),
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
          ? jsonResponse({'code': 'unavailable', 'message': ''}, status: 503)
          : _page(['First', 'Second']),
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
      (_) => jsonResponse({
        'items': [
          {'id': 'one', 'createdAt': _time},
        ],
        'nextCursor': null,
      }),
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
    expect(result.valueOrNull?.items, isNotEmpty);
  });
}
