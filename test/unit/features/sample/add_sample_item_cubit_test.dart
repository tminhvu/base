import 'dart:async';
import 'dart:ui';

import 'package:base_app/data/sources/base_api.dart';
import 'package:base_app/features/sample/data/sample_item_creator_impl.dart';
import 'package:base_app/features/sample/presentation/cubit/add_sample_item_cubit.dart';
import 'package:base_app/l10n/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_http_adapter.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final sent = <Map<String, dynamic>>[];
  setUp(sent.clear);

  /// Makes the ids `id-1`, `id-2`…; its clock is a minute later at each look.
  AddSampleItemCubit cubitAnswering(
    FutureOr<ResponseBody> Function(Map<String, dynamic> item) handler,
  ) {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = FakeHttpAdapter((options) {
        sent.add(options.data as Map<String, dynamic>);
        return handler(sent.last);
      });
    var ids = 0;
    var minutes = 0;
    final cubit = AddSampleItemCubit(
      SampleItemCreatorImpl(api: BaseApi(dio)),
      newId: () => 'id-${++ids}',
      clock: () => DateTime(2026, 12, 31, 9, ++minutes),
    );
    addTearDown(cubit.close);
    return cubit;
  }

  ResponseBody refused() =>
      jsonResponse({'code': 'unavailable', 'message': ''}, status: 503);

  test('what is added is sent with an id and a time of the app’s', () async {
    final cubit = cubitAnswering(jsonResponse);

    await cubit.add('Milk');

    expect(sent.single['id'], 'id-1');
    expect(sent.single['name'], 'Milk');
    expect(
      sent.single['createdAt'],
      matches(r'^2026-12-31T09:01:00[+-]\d{2}:\d{2}$'),
    );
    expect(cubit.state.added?.name, 'Milk');
    expect(cubit.state.isLoading, isFalse);
  });

  test(
    'one that failed is sent again as it was, so it is there once',
    () async {
      final cubit = cubitAnswering(
        (item) => sent.length == 1 ? refused() : jsonResponse(item),
      );

      await cubit.add('Milk');
      expect(cubit.state.error, en.error_try_later);
      expect(cubit.state.added, isNull);

      await cubit.add('Milk');
      expect(sent.last, sent.first);
      expect(cubit.state.error, isNull);
      expect(cubit.state.added?.id, 'id-1');
    },
  );

  test('another one, or the next of the same name, is a new one', () async {
    final cubit = cubitAnswering(
      (item) => sent.length == 1 ? refused() : jsonResponse(item),
    );

    await cubit.add('Milk');
    await cubit.add('Bread');
    await cubit.add('Bread');

    expect(sent.map((item) => item['id']), ['id-1', 'id-2', 'id-3']);
  });
}
