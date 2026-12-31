import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/load_state.dart';
import '../domain/history_repository.dart';
import '../domain/session_record.dart';

final class HistoryCubit extends Cubit<LoadState<List<SessionRecord>>> {
  HistoryCubit(this._repository) : super(const Loading());

  final HistoryRepository _repository;

  Future<void> load() async {
    try {
      final records = await _repository.all();
      if (!isClosed) emit(Loaded(records));
    } on Exception {
      if (!isClosed) emit(const LoadFailed());
    }
  }

  /// False if it is still there.
  Future<bool> delete(SessionRecord record) async {
    if (state case Loaded(value: final records)) {
      emit(
        Loaded([
          for (final other in records)
            if (other.id != record.id) other,
        ]),
      );
    }
    return _changeThenReload(() => _repository.delete(record.id!));
  }

  /// Puts a deleted record back. It sorts itself into place by date.
  Future<bool> restore(SessionRecord record) =>
      _changeThenReload(() => _repository.add(record));

  Future<bool> _changeThenReload(Future<void> Function() change) async {
    try {
      await change();
      return true;
    } on Exception {
      return false;
    } finally {
      await load();
    }
  }
}
