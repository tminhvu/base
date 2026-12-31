// tool/new_feature.dart
//
// Writes a new feature in the shape of the sample feature, so every feature
// of every app starts from the same files. Run from the repo root:
//
//   dart run tool/new_feature.dart <feature_name>      # snake_case
//
// It writes, for `orders`:
//   - lib/features/orders/{domain,data,presentation/cubit}/…
//   - lib/data/models/orders/orders_item_model.dart
//   - test/unit/features/orders/orders_cubit_test.dart
// and adds the endpoint to `BaseApi`, the registrations to `di.dart` and the
// operation, with an example, to `api.openapi.yaml`, each at its `new-feature:`
// marker line. The dev server (`tool/dev_server/`) then answers it at once.
//
// The feature loads a list of `<Name>Item` from `GET /v1/<name>-items`, a page at
// a time. That is the starting point: rename the entity, its fields and the
// path to the real ones, in the YAML too, then rerun build_runner and
// `tool/contract/build.dart`. One that also adds to its list: see
// `sample_item_creator.dart` and the files that go with it.
//
// `test/unit/tool/new_feature_test.dart` fails when these templates and the
// sample feature differ, so change both together.
// ignore_for_file: avoid_print

import 'dart:io';

import 'contract/contract_asset.dart';

const endpointMarker = '// new-feature:endpoints';
const registrationMarker = '// new-feature:registrations';
const operationMarker = '# new-feature:operations';
const schemaMarker = '# new-feature:schemas';

void main(List<String> argv) {
  if (argv.length != 1 || !isValidFeatureName(argv.single)) {
    stderr.writeln(
      'Usage: dart run tool/new_feature.dart <feature_name>\n'
      'The name is snake_case: letters, digits and "_", a letter first.',
    );
    exit(64);
  }
  final snake = argv.single;
  final pubspec = File('pubspec.yaml');
  final baseApi = File('lib/data/sources/base_api.dart');
  final di = File('lib/app/di/di.dart');
  // An app that asks someone else's API has none.
  final contract = File(contractSource);
  if (!pubspec.existsSync() || !baseApi.existsSync() || !di.existsSync()) {
    stderr.writeln('Run from the repository root.');
    exit(66);
  }
  if (Directory('lib/features/$snake').existsSync()) {
    stderr.writeln('lib/features/$snake already exists.');
    exit(65);
  }

  final files = renderFeature(snake: snake, package: packageName(pubspec));
  final String newBaseApi;
  final String newDi;
  final String? newContract;
  try {
    newBaseApi = addEndpoint(baseApi.readAsStringSync(), snake);
    newDi = addRegistrations(di.readAsStringSync(), snake);
    newContract = contract.existsSync()
        ? addOperation(contract.readAsStringSync(), snake)
        : null;
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exit(65);
  }

  files.forEach((path, content) {
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
    print('  wrote:   $path');
  });
  baseApi.writeAsStringSync(newBaseApi);
  print('  updated: ${baseApi.path}');
  di.writeAsStringSync(newDi);
  print('  updated: ${di.path}');
  if (newContract != null) {
    contract.writeAsStringSync(newContract);
    File(contractAsset).writeAsStringSync(contractAssetOf(newContract));
    print('  updated: ${contract.path} and $contractAsset');
  }

  // Long names wrap differently; the formatter gives the final layout.
  Process.runSync('dart', ['format', ...files.keys, baseApi.path, di.path]);

  print('\nDone. Next:');
  print('  dart run build_runner build --delete-conflicting-outputs');
  print('  flutter test test/unit/features/$snake');
  print('  Rename ${pascalCase(snake)}Item, its fields and the path.');
  if (newContract != null) {
    print(
      '  Raise `info.version` of ${contract.path} with the final shape, then',
    );
    print('  dart run tool/contract/build.dart');
  }
}

bool isValidFeatureName(String name) =>
    RegExp(r'^[a-z][a-z0-9]*(_[a-z0-9]+)*$').hasMatch(name);

/// `user_profile` → `UserProfile`.
String pascalCase(String snake) => snake
    .split('_')
    .map((word) => word[0].toUpperCase() + word.substring(1))
    .join();

/// The `name:` of the pubspec.
String packageName(File pubspec) {
  final match = RegExp(
    r'^name:\s*(\S+)',
    multiLine: true,
  ).firstMatch(pubspec.readAsStringSync());
  if (match == null) {
    throw const FormatException('pubspec.yaml has no name.');
  }
  return match.group(1)!;
}

/// The new files of the feature [snake]: path from the repo root → content.
Map<String, String> renderFeature({
  required String snake,
  required String package,
}) {
  String fill(String template) => template
      .replaceAll('{{Pascal}}', pascalCase(snake))
      .replaceAll('{{kebab}}', snake.replaceAll('_', '-'))
      .replaceAll('{{snake}}', snake)
      .replaceAll('{{package}}', package);

  return {
    for (final MapEntry(key: path, value: body) in _templates.entries)
      fill(path): fill(path.startsWith('test/') ? body : '// $path\n$body'),
  };
}

/// [baseApiSource] with the feature's endpoint and model import added.
String addEndpoint(String baseApiSource, String snake) {
  final pascal = pascalCase(snake);
  final kebab = snake.replaceAll('_', '-');
  final withEndpoint = _insertBeforeMarker(
    baseApiSource,
    endpointMarker,
    "  @GET('/v1/$kebab-items')\n"
    '  Future<${pascal}ItemPageModel> fetch${pascal}Items({\n'
    "    @Query('cursor') String? cursor,\n"
    '  });\n\n',
  );
  return _addRelativeImports(withEndpoint, [
    '../models/$snake/${snake}_item_model.dart',
  ]);
}

/// [diSource] with the feature's registrations and imports added.
String addRegistrations(String diSource, String snake) {
  final pascal = pascalCase(snake);
  final withBlock = _insertBeforeMarker(
    diSource,
    registrationMarker,
    '  // ---- $pascal feature ----\n'
    '  getIt.registerLazySingleton<${pascal}Repository>(\n'
    '    () => ${pascal}RepositoryImpl(api: getIt<BaseApi>()),\n'
    '  );\n'
    '  getIt.registerFactory<${pascal}Cubit>(\n'
    '    () => ${pascal}Cubit(getIt<${pascal}Repository>()),\n'
    '  );\n'
    '  if (fakeBackend != null) register${pascal}Fakes(fakeBackend);\n\n',
  );
  return _addRelativeImports(withBlock, [
    '../../features/$snake/data/${snake}_fakes.dart',
    '../../features/$snake/data/${snake}_repository_impl.dart',
    '../../features/$snake/domain/${snake}_repository.dart',
    '../../features/$snake/presentation/cubit/${snake}_cubit.dart',
  ]);
}

/// [yaml] with the feature's operation and its schemas added.
String addOperation(String yaml, String snake) {
  String fill(String template) => template
      .replaceAll('{{Pascal}}', pascalCase(snake))
      .replaceAll('{{kebab}}', snake.replaceAll('_', '-'))
      .replaceAll('{{words}}', snake.replaceAll('_', ' '));
  return _insertBeforeMarker(
    _insertBeforeMarker(yaml, operationMarker, fill(_operationTemplate)),
    schemaMarker,
    fill(_schemaTemplate),
  );
}

String _insertBeforeMarker(String source, String marker, String block) {
  final lines = source.split('\n');
  final index = lines.indexWhere((line) => line.trim().startsWith(marker));
  if (index < 0) {
    throw FormatException('Marker line "$marker" not found.');
  }
  lines.insert(index, block.substring(0, block.length - 1));
  return lines.join('\n');
}

/// Adds [uris] to the file's relative imports and keeps them sorted, as the
/// `directives_ordering` lint wants.
String _addRelativeImports(String source, List<String> uris) {
  final relativeImport = RegExp(r"^import '(\.[^']*)';$");
  final lines = source.split('\n');
  final existing = [
    for (final line in lines)
      if (relativeImport.firstMatch(line) case final match?) match.group(1)!,
  ];
  final sorted = {...existing, ...uris}.toList()..sort();
  final block = [for (final uri in sorted) "import '$uri';"];

  final first = lines.indexWhere(relativeImport.hasMatch);
  if (first >= 0) {
    final last = lines.lastIndexWhere(relativeImport.hasMatch);
    if (last - first + 1 != existing.length) {
      throw const FormatException(
        'The relative imports are not one block; add the import by hand.',
      );
    }
    lines.replaceRange(first, last + 1, block);
    return lines.join('\n');
  }
  // No relative import yet: a new group after the last `package:` import.
  final lastPackage = lines.lastIndexWhere(
    (line) => line.startsWith("import 'package:"),
  );
  if (lastPackage < 0) {
    throw const FormatException('No import to add the new ones after.');
  }
  lines.insertAll(lastPackage + 1, ['', ...block]);
  return lines.join('\n');
}

const _operationTemplate = r'''
  /v1/{{kebab}}-items:
    parameters:
      - $ref: '#/components/parameters/AppBuild'
      - $ref: '#/components/parameters/AppPlatform'
    get:
      tags: [{{kebab}}]
      operationId: list{{Pascal}}Items
      summary: The user's {{words}} items
      description: |
        **For:** the {{words}} page.

        The newest first, 20 on a page.
      parameters:
        - $ref: '#/components/parameters/Cursor'
      responses:
        '200':
          description: A page of them. Empty for a user who has none.
          content:
            application/json:
              schema: { $ref: '#/components/schemas/{{Pascal}}ItemPage' }
              example:
                items:
                  - id: 7c1d2f7a-9d0b-4b52-9f0f-1d4c5b6a7e80
                    name: Second
                    createdAt: '2026-12-30T21:04:00+07:00'
                  - id: 2b9e4a10-5c3f-4e6d-8a7b-0f1e2d3c4b5a
                    name: First
                    createdAt: '2026-12-29T08:30:00+07:00'
                nextCursor: null
        '400': { $ref: '#/components/responses/BadRequest' }
        '401': { $ref: '#/components/responses/Unauthorized' }
        '426': { $ref: '#/components/responses/UpdateRequired' }
        '429': { $ref: '#/components/responses/TooManyRequests' }
        '503': { $ref: '#/components/responses/ServiceUnavailable' }

''';

const _schemaTemplate = r'''
    {{Pascal}}Item:
      type: object
      required: [id, name, createdAt]
      properties:
        id: { $ref: '#/components/schemas/RecordId' }
        name:
          type: string
          minLength: 1
          maxLength: 200
        createdAt: { $ref: '#/components/schemas/Time' }

    {{Pascal}}ItemPage:
      type: object
      required: [items, nextCursor]
      properties:
        items:
          type: array
          items: { $ref: '#/components/schemas/{{Pascal}}Item' }
        nextCursor:
          type: [string, 'null']

''';

// Each lib file starts with a `// <its path>` line, added by [renderFeature].
const _templates = <String, String>{
  'lib/data/models/{{snake}}/{{snake}}_item_model.dart': r'''
//
// Wire models of `GET /v1/{{kebab}}-items`. `checked: true` makes a shape mismatch
// a `ParseFailure` that names the class and the key.
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../domain/time/offset_time.dart';
import '../offset_time_converter.dart';

part '{{snake}}_item_model.g.dart';

@JsonSerializable(checked: true, createToJson: false)
class {{Pascal}}ItemPageModel extends Equatable {
  const {{Pascal}}ItemPageModel({required this.items, required this.nextCursor});

  factory {{Pascal}}ItemPageModel.fromJson(Map<String, dynamic> json) =>
      _${{Pascal}}ItemPageModelFromJson(json);

  final List<{{Pascal}}ItemModel> items;
  final String? nextCursor;

  @override
  List<Object?> get props => [items, nextCursor];
}

@JsonSerializable(checked: true, createToJson: false)
@OffsetTimeConverter()
class {{Pascal}}ItemModel extends Equatable {
  const {{Pascal}}ItemModel({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  factory {{Pascal}}ItemModel.fromJson(Map<String, dynamic> json) =>
      _${{Pascal}}ItemModelFromJson(json);

  final String id;
  final String name;
  final OffsetTime createdAt;

  @override
  List<Object?> get props => [id, name, createdAt];
}
''',
  'lib/features/{{snake}}/domain/{{snake}}_item.dart': r'''
import 'package:equatable/equatable.dart';

import '../../../domain/time/offset_time.dart';

/// What the app means by an item. Pure Dart: the JSON shape stays in
/// `{{Pascal}}ItemModel`, in the data layer.
class {{Pascal}}Item extends Equatable {
  const {{Pascal}}Item({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  final String id;
  final String name;
  final OffsetTime createdAt;

  @override
  List<Object?> get props => [id, name, createdAt];
}

/// A page of the list, or the pages read so far as one.
class {{Pascal}}ItemPage extends Equatable {
  const {{Pascal}}ItemPage({this.items = const [], this.nextCursor});

  final List<{{Pascal}}Item> items;

  /// Where the next page starts; null after the last one.
  final String? nextCursor;

  {{Pascal}}ItemPage followedBy({{Pascal}}ItemPage next) => {{Pascal}}ItemPage(
    items: [...items, ...next.items],
    nextCursor: next.nextCursor,
  );

  @override
  List<Object?> get props => [items, nextCursor];
}
''',
  'lib/features/{{snake}}/domain/{{snake}}_repository.dart': r'''
import '../../../core/exceptions/result.dart';
import '{{snake}}_item.dart';

/// Contract the presentation layer depends on. Returns a [Result]: an
/// implementation never throws across the layer boundary.
abstract class {{Pascal}}Repository {
  /// The page at [cursor], the `nextCursor` of the one before; the first page
  /// without one.
  Future<Result<{{Pascal}}ItemPage>> fetchItems({String? cursor});
}
''',
  'lib/features/{{snake}}/data/{{snake}}_fakes.dart': r'''
import '../../../data/sources/fake/fake_backend.dart';

/// The answers of this feature's endpoints when the app runs on the fake
/// backend (`--dart-define=FAKE_API=true`).
void register{{Pascal}}Fakes(FakeBackend backend) {
  backend.on(
    'GET',
    '/v1/{{kebab}}-items',
    (_) => {
      'items': [
        {
          'id': '7c1d2f7a-9d0b-4b52-9f0f-1d4c5b6a7e80',
          'name': 'Second',
          'createdAt': '2026-12-30T21:04:00+07:00',
        },
        {
          'id': '2b9e4a10-5c3f-4e6d-8a7b-0f1e2d3c4b5a',
          'name': 'First',
          'createdAt': '2026-12-29T08:30:00+07:00',
        },
      ],
      'nextCursor': null,
    },
  );
}
''',
  'lib/features/{{snake}}/data/{{snake}}_repository_impl.dart': r'''
import '../../../core/exceptions/result.dart';
import '../../../data/models/{{snake}}/{{snake}}_item_model.dart';
import '../../../data/repositories/repository.dart';
import '../../../data/sources/base_api.dart';
import '../domain/{{snake}}_item.dart';
import '../domain/{{snake}}_repository.dart';

class {{Pascal}}RepositoryImpl extends BaseRepository implements {{Pascal}}Repository {
  const {{Pascal}}RepositoryImpl({required this.api});

  final BaseApi api;

  @override
  Future<Result<{{Pascal}}ItemPage>> fetchItems({String? cursor}) =>
      request(() async => _toPage(await api.fetch{{Pascal}}Items(cursor: cursor)));

  // The mapping lives here, not on the model: `data/` must not import a
  // feature.
  static {{Pascal}}ItemPage _toPage({{Pascal}}ItemPageModel model) => {{Pascal}}ItemPage(
    items: [for (final item in model.items) toEntity(item)],
    nextCursor: model.nextCursor,
  );

  static {{Pascal}}Item toEntity({{Pascal}}ItemModel model) =>
      {{Pascal}}Item(id: model.id, name: model.name, createdAt: model.createdAt);
}
''',
  'lib/features/{{snake}}/presentation/cubit/{{snake}}_state.dart': r'''
import '../../../cubit/cubit.dart';
import '../../domain/{{snake}}_item.dart';

class {{Pascal}}State extends BaseState {
  const {{Pascal}}State({
    this.page = const {{Pascal}}ItemPage(),
    super.isLoading,
    super.error,
    super.cubitStatus,
  });

  /// The pages read so far.
  final {{Pascal}}ItemPage page;

  List<{{Pascal}}Item> get items => page.items;

  bool get hasMore => page.nextCursor != null;

  @override
  {{Pascal}}State copyWith({
    {{Pascal}}ItemPage? page,
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return {{Pascal}}State(
      page: page ?? this.page,
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }

  @override
  List<Object?> get props => [...super.props, page];
}
''',
  'lib/features/{{snake}}/presentation/cubit/{{snake}}_cubit.dart': r'''
import '../../../../core/exceptions/result.dart';
import '../../../cubit/cubit.dart';
import '../../domain/{{snake}}_item.dart';
import '../../domain/{{snake}}_repository.dart';
import '{{snake}}_state.dart';

class {{Pascal}}Cubit extends BaseCubit<{{Pascal}}State> {
  {{Pascal}}Cubit(this._repository) : super(const {{Pascal}}State());

  final {{Pascal}}Repository _repository;

  /// Reads the list from its start. A second call while the first is still
  /// loading does nothing.
  Future<void> load() =>
      runExclusive(() => _read(after: const {{Pascal}}ItemPage()));

  /// Reads the next page, for a list scrolled to its end. Does nothing after
  /// the last one.
  Future<void> loadMore() => runExclusive(() async {
    if (state.hasMore) await _read(after: state.page);
  });

  Future<void> _read({required {{Pascal}}ItemPage after}) async {
    // `error: null` — a new attempt must not keep the last attempt's error.
    emit(state.copyWith(isLoading: true, error: null));
    final result = await _repository.fetchItems(cursor: after.nextCursor);
    // The page may be gone by now; emitting on a closed cubit throws.
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(isLoading: false, page: after.followedBy(value)));
      case Err(:final failure):
        showFailure(failure);
    }
  }
}
''',
  'test/unit/features/{{snake}}/{{snake}}_cubit_test.dart': r'''
import 'dart:async';
import 'dart:ui';

import 'package:{{package}}/core/exceptions/failure.dart';
import 'package:{{package}}/data/sources/base_api.dart';
import 'package:{{package}}/data/sources/fake/fake_backend.dart';
import 'package:{{package}}/domain/time/offset_time.dart';
import 'package:{{package}}/features/{{snake}}/data/{{snake}}_fakes.dart';
import 'package:{{package}}/features/{{snake}}/data/{{snake}}_repository_impl.dart';
import 'package:{{package}}/features/{{snake}}/domain/{{snake}}_item.dart';
import 'package:{{package}}/features/{{snake}}/presentation/cubit/{{snake}}_cubit.dart';
import 'package:{{package}}/features/{{snake}}/presentation/cubit/{{snake}}_state.dart';
import 'package:{{package}}/l10n/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_http_adapter.dart';

/// The real repository on a real Dio; only the network is fake.
{{Pascal}}RepositoryImpl _repositoryAnswering(
  FutureOr<ResponseBody> Function(RequestOptions options) handler,
) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = FakeHttpAdapter(handler);
  return {{Pascal}}RepositoryImpl(api: BaseApi(dio));
}

{{Pascal}}Cubit _cubitAnswering(
  FutureOr<ResponseBody> Function(RequestOptions options) handler,
) {
  final cubit = {{Pascal}}Cubit(_repositoryAnswering(handler));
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
        {{Pascal}}Item(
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
    final states = <{{Pascal}}State>[];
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
    expect(failure?.message, startsWith('{{Pascal}}ItemModel.name'));
  });

  test('the fake answers decode through the real API and model', () async {
    // Keeps the fakes honest: a model change that the fakes miss fails here.
    final backend = FakeBackend(
      config: const FakeBackendConfig(delay: Duration.zero),
    );
    register{{Pascal}}Fakes(backend);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = backend;

    final result = await {{Pascal}}RepositoryImpl(api: BaseApi(dio)).fetchItems();

    expect(result.failureOrNull, isNull);
    expect(result.valueOrNull?.items, isNotEmpty);
  });
}
''',
};
