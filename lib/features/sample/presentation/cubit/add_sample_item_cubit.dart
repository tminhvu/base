// lib/features/sample/presentation/cubit/add_sample_item_cubit.dart
//
// EXAMPLE — part of the sample feature (see
// `../../domain/sample_repository.dart`).
import '../../../../core/exceptions/result.dart';
import '../../../../domain/record_id.dart';
import '../../../../domain/time/offset_time.dart';
import '../../../cubit/cubit.dart';
import '../../domain/sample_item.dart';
import '../../domain/sample_item_creator.dart';
import 'add_sample_item_state.dart';

/// Apart from the list's cubit, so an item that could not be added leaves the
/// list as it is.
class AddSampleItemCubit extends BaseCubit<AddSampleItemState> {
  AddSampleItemCubit(
    this._creator, {
    String Function() newId = newRecordId,
    DateTime Function() clock = DateTime.now,
  }) : _newId = newId,
       _clock = clock,
       super(const AddSampleItemState());

  final SampleItemCreator _creator;
  final String Function() _newId;
  final DateTime Function() _clock;

  /// The one whose sending failed. The backend may have kept it with only the
  /// answer lost, so a new try sends it as it was, under the same id.
  SampleItem? _unsent;

  Future<void> add(String name) => runExclusive(() async {
    emit(state.copyWith(isLoading: true, error: null));
    final item = switch (_unsent) {
      final unsent? when unsent.name == name => unsent,
      _ => SampleItem(
        id: _newId(),
        name: name,
        createdAt: OffsetTime.of(_clock()),
      ),
    };
    _unsent = item;
    final result = await _creator.create(item);
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        _unsent = null;
        emit(state.copyWith(isLoading: false, added: value));
      case Err(:final failure):
        showFailure(failure);
    }
  });
}
