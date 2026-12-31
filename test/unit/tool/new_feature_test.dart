import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import '../../../tool/contract/contract_asset.dart';
import '../../../tool/new_feature.dart';

/// [source] without its leading comment lines: the sample's files say
/// "EXAMPLE, delete me" there, a generated feature's do not.
String _withoutHeader(String source) =>
    source.split('\n').skipWhile((line) => line.startsWith('//')).join('\n');

void main() {
  final package = packageName(File('pubspec.yaml'));

  test(
    'the templates and the sample feature are the same code',
    () {
      final rendered = renderFeature(snake: 'sample', package: package);

      expect(rendered, hasLength(8));
      rendered.forEach((path, content) {
        expect(
          _withoutHeader(content),
          _withoutHeader(File(path).readAsStringSync()),
          reason: '$path differs from its template in tool/new_feature.dart',
        );
      });
    },
    // An app that deleted the sample keeps the generator.
    skip: !Directory('lib/features/sample').existsSync(),
  );

  test('a name of several words is cased for each place it goes', () {
    final rendered = renderFeature(snake: 'user_profile', package: 'my_app');

    final repository =
        rendered['lib/features/user_profile/data/'
            'user_profile_repository_impl.dart'];
    expect(repository, contains('class UserProfileRepositoryImpl'));
    expect(repository, contains('api.fetchUserProfileItems(cursor: cursor)'));
    expect(
      rendered['lib/data/models/user_profile/user_profile_item_model.dart'],
      contains('GET /v1/user-profile-items'),
    );
    expect(
      rendered['test/unit/features/user_profile/user_profile_cubit_test.dart'],
      contains("import 'package:my_app/features/user_profile/"),
    );
  });

  test('feature names are snake_case', () {
    expect(isValidFeatureName('orders'), isTrue);
    expect(isValidFeatureName('user_profile2'), isTrue);
    expect(isValidFeatureName('UserProfile'), isFalse);
    expect(isValidFeatureName('user-profile'), isFalse);
    expect(isValidFeatureName('2fa'), isFalse);
    expect(isValidFeatureName('user__profile'), isFalse);
  });

  group('addEndpoint', () {
    const api = '''
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/sample/sample_item_model.dart';

part 'base_api.g.dart';

@RestApi()
abstract class BaseApi {
  factory BaseApi(Dio dio, {String? baseUrl}) = _BaseApi;

  // new-feature:endpoints (tool/new_feature.dart inserts above this line)
}
''';

    test('adds the endpoint above the marker and the import in order', () {
      final result = addEndpoint(api, 'orders');

      expect(
        result,
        contains(
          "  @GET('/v1/orders-items')\n"
          '  Future<OrdersItemPageModel> fetchOrdersItems({\n'
          "    @Query('cursor') String? cursor,\n"
          '  });\n'
          '\n'
          '  // new-feature:endpoints',
        ),
      );
      expect(
        result,
        contains(
          "import '../models/orders/orders_item_model.dart';\n"
          "import '../models/sample/sample_item_model.dart';\n",
        ),
      );
    });

    test('starts the relative imports when there are none', () {
      final noRelative = api.replaceFirst(
        "\nimport '../models/sample/sample_item_model.dart';\n",
        '',
      );

      final result = addEndpoint(noRelative, 'orders');

      expect(
        result,
        contains(
          "import 'package:retrofit/retrofit.dart';\n"
          '\n'
          "import '../models/orders/orders_item_model.dart';\n",
        ),
      );
    });

    test('says so when the marker line is gone', () {
      expect(
        () => addEndpoint(api.replaceFirst('new-feature', 'x'), 'orders'),
        throwsFormatException,
      );
    });
  });

  group('addOperation', () {
    final yaml = File(contractSource).existsSync()
        ? File(contractSource).readAsStringSync()
        : '';
    final skip = yaml.isEmpty ? 'the app has no YAML' : null;

    test('the YAML has the operation, with an example of its schema', () {
      final asset =
          jsonDecode(contractAssetOf(addOperation(yaml, 'zz_user_orders')))
              as Map<String, dynamic>;
      expect(
        asset['operations'],
        contains(
          isA<Map<String, dynamic>>()
              .having((it) => it['method'], 'method', 'GET')
              .having((it) => it['path'], 'path', '/v1/zz-user-orders-items'),
        ),
      );

      final document =
          loadYaml(addOperation(yaml, 'zz_user_orders')) as YamlMap;
      final get =
          ((document['paths'] as YamlMap)['/v1/zz-user-orders-items']
                  as YamlMap)['get']
              as YamlMap;
      expect(get['operationId'], 'listZzUserOrdersItems');
      expect(get['summary'], "The user's zz user orders items");
      final example = [
        'responses',
        '200',
        'content',
        'application/json',
        'example',
      ].fold<Object?>(get, (node, key) => (node! as YamlMap)[key]);
      final page = (asset['schemas'] as Map)['ZzUserOrdersItemPage'] as Map;
      expect((example! as YamlMap).keys, (page['properties'] as Map).keys);
    }, skip: skip);

    test('a second feature goes in after the first', () {
      // Names no app has a feature of.
      final both = addOperation(addOperation(yaml, 'zz_one'), 'zz_two');

      expect(both.indexOf('/v1/zz-one-items'), greaterThan(0));
      expect(
        both.indexOf('/v1/zz-two-items'),
        greaterThan(both.indexOf('/v1/zz-one-items')),
      );
      expect(() => contractAssetOf(both), returnsNormally);
    }, skip: skip);
  });

  test('addRegistrations works on the real di.dart', () {
    final result = addRegistrations(
      File('lib/app/di/di.dart').readAsStringSync(),
      'orders',
    );

    expect(
      result,
      contains(
        '  // ---- Orders feature ----\n'
        '  getIt.registerLazySingleton<OrdersRepository>(\n'
        '    () => OrdersRepositoryImpl(api: getIt<BaseApi>()),\n'
        '  );\n'
        '  getIt.registerFactory<OrdersCubit>(\n'
        '    () => OrdersCubit(getIt<OrdersRepository>()),\n'
        '  );\n'
        '  if (fakeBackend != null) registerOrdersFakes(fakeBackend);\n'
        '\n'
        '  // new-feature:registrations',
      ),
    );
    expect(
      result,
      contains(
        "import '../../features/orders/presentation/cubit/orders_cubit.dart';",
      ),
    );
    // Still one sorted block.
    final imports = RegExp(
      r"^import '(\.[^']*)';$",
      multiLine: true,
    ).allMatches(result).map((m) => m.group(1)!).toList();
    expect(imports, [...imports]..sort());
  });
}
