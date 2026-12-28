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
// and adds the endpoint to `BaseApi` and the registrations to `di.dart`, at
// their `new-feature:` marker lines.
//
// The feature loads a list of `<Name>Item` from `GET /<name>-items`. That is
// the starting point: rename the entity, its fields and the path to the real
// ones, then rerun build_runner.
//
// `test/unit/tool/new_feature_test.dart` fails when these templates and the
// sample feature differ, so change both together.
// ignore_for_file: avoid_print

import 'dart:io';

const endpointMarker = '// new-feature:endpoints';
const registrationMarker = '// new-feature:registrations';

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
  try {
    newBaseApi = addEndpoint(baseApi.readAsStringSync(), snake);
    newDi = addRegistrations(di.readAsStringSync(), snake);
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

  // Long names wrap differently; the formatter gives the final layout.
  Process.runSync('dart', ['format', ...files.keys, baseApi.path, di.path]);

  print('\nDone. Next:');
  print('  dart run build_runner build --delete-conflicting-outputs');
  print('  flutter test test/unit/features/$snake');
  print('  Rename ${pascalCase(snake)}Item, its fields and the path.');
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
    "  @GET('/$kebab-items')\n"
    '  Future<List<${pascal}ItemModel>> fetch${pascal}Items();\n\n',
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

// Each lib file starts with a `// <its path>` line, added by [renderFeature].
const _templates = <String, String>{
  'lib/data/models/{{snake}}/{{snake}}_item_model.dart': r'''
//
// Wire model for one item of `GET /{{kebab}}-items`. `checked: true` makes a
// shape mismatch a `ParseFailure` that names the class and the key.
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part '{{snake}}_item_model.g.dart';

@JsonSerializable(checked: true, createToJson: false)
class {{Pascal}}ItemModel extends Equatable {
  const {{Pascal}}ItemModel({required this.id, required this.name});

  factory {{Pascal}}ItemModel.fromJson(Map<String, dynamic> json) =>
      _${{Pascal}}ItemModelFromJson(json);

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}
''',
  'lib/features/{{snake}}/domain/{{snake}}_item.dart': r'''
import 'package:equatable/equatable.dart';

/// What the app means by an item. Pure Dart: the JSON shape stays in
/// `{{Pascal}}ItemModel`, in the data layer.
class {{Pascal}}Item extends Equatable {
  const {{Pascal}}Item({required this.id, required this.name});

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}
''',
  'lib/features/{{snake}}/domain/{{snake}}_repository.dart': r'''
import '../../../core/exceptions/result.dart';
import '{{snake}}_item.dart';

/// Contract the presentation layer depends on. Returns a [Result]: an
/// implementation never throws across the layer boundary.
abstract class {{Pascal}}Repository {
  Future<Result<List<{{Pascal}}Item>>> fetchItems();
}
''',
  'lib/features/{{snake}}/data/{{snake}}_fakes.dart': r'''
import '../../../data/sources/fake/fake_backend.dart';

/// The answers of this feature's endpoints when the app runs on the fake
/// backend (`--dart-define=FAKE_API=true`).
void register{{Pascal}}Fakes(FakeBackend backend) {
  backend.on(
    'GET',
    '/{{kebab}}-items',
    (_) => [
      {'id': 1, 'name': 'First'},
      {'id': 2, 'name': 'Second'},
      {'id': 3, 'name': 'Third'},
    ],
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
  Future<Result<List<{{Pascal}}Item>>> fetchItems() => request(
    () async => (await api.fetch{{Pascal}}Items()).map(_toEntity).toList(),
  );

  // The mapping lives here, not on the model: `data/` must not import a
  // feature.
  static {{Pascal}}Item _toEntity({{Pascal}}ItemModel model) =>
      {{Pascal}}Item(id: model.id, name: model.name);
}
''',
  'lib/features/{{snake}}/presentation/cubit/{{snake}}_state.dart': r'''
import '../../../cubit/cubit.dart';
import '../../domain/{{snake}}_item.dart';

class {{Pascal}}State extends BaseState {
  const {{Pascal}}State({
    this.items = const [],
    super.isLoading,
    super.error,
    super.cubitStatus,
  });

  final List<{{Pascal}}Item> items;

  @override
  {{Pascal}}State copyWith({
    List<{{Pascal}}Item>? items,
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return {{Pascal}}State(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }

  @override
  List<Object?> get props => [...super.props, items];
}
''',
  'lib/features/{{snake}}/presentation/cubit/{{snake}}_cubit.dart': r'''
import '../../../../core/exceptions/result.dart';
import '../../../cubit/cubit.dart';
import '../../domain/{{snake}}_repository.dart';
import '{{snake}}_state.dart';

class {{Pascal}}Cubit extends BaseCubit<{{Pascal}}State> {
  {{Pascal}}Cubit(this._repository) : super(const {{Pascal}}State());

  final {{Pascal}}Repository _repository;

  /// A second call while the first is still loading does nothing.
  Future<void> load() => runExclusive(() async {
    // `error: null` — a new attempt must not keep the last attempt's error.
    emit(state.copyWith(isLoading: true, error: null));
    final result = await _repository.fetchItems();
    // The page may be gone by now; emitting on a closed cubit throws.
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(isLoading: false, items: value));
      case Err(:final failure):
        showFailure(failure);
    }
  });
}
''',
  'test/unit/features/{{snake}}/{{snake}}_cubit_test.dart': r'''
import 'dart:async';
import 'dart:ui';

import 'package:{{package}}/core/exceptions/failure.dart';
import 'package:{{package}}/data/sources/base_api.dart';
import 'package:{{package}}/data/sources/fake/fake_backend.dart';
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
      {{Pascal}}Item(id: 1, name: 'First'),
      {{Pascal}}Item(id: 2, name: 'Second'),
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
      (_) => jsonResponse([
        {'id': 1},
      ]),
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
    expect(result.valueOrNull, isNotEmpty);
  });
}
''',
};
