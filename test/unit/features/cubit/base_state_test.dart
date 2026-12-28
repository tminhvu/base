import 'package:base_app/features/cubit/base_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _State extends BaseState {
  const _State({super.isLoading, super.error, super.cubitStatus});

  @override
  _State copyWith({
    bool? isLoading,
    Object? error = BaseState.errorSentinel,
    CubitStatus? cubitStatus,
  }) {
    return _State(
      isLoading: isLoading ?? this.isLoading,
      error: resolveError(error),
      cubitStatus: cubitStatus ?? this.cubitStatus,
    );
  }
}

void main() {
  const failed = _State(error: 'boom', cubitStatus: CubitStatus.snackbar);

  test('omitted fields are preserved', () {
    final next = failed.copyWith(isLoading: true);
    expect(next.error, 'boom');
    expect(next.cubitStatus, CubitStatus.snackbar);
    expect(next.isLoading, isTrue);
  });

  test('explicit null clears the error', () {
    expect(failed.copyWith(error: null).error, isNull);
  });

  test('a new error replaces the old one', () {
    expect(failed.copyWith(error: 'other').error, 'other');
  });
}
