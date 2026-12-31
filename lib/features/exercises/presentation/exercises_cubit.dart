import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/load_state.dart';
import '../domain/exercise.dart';
import '../domain/exercise_repository.dart';

/// The list in the user's order. Changes show at once; if storage refuses one,
/// the list goes back to what is stored and the call returns false.
final class ExercisesCubit extends Cubit<LoadState<List<Exercise>>> {
  ExercisesCubit(this._repository) : super(const Loading());

  final ExerciseRepository _repository;

  List<Exercise> get _list => switch (state) {
    Loaded(:final value) => value,
    _ => const [],
  };

  Future<void> load() async {
    try {
      final exercises = await _repository.all();
      if (!isClosed) emit(Loaded(exercises));
    } on Exception {
      if (!isClosed) emit(const LoadFailed());
    }
  }

  Future<bool> save(Exercise exercise) async {
    try {
      final saved = await _repository.save(exercise);
      emit(
        Loaded(
          exercise.id == null
              ? [..._list, saved]
              : [
                  for (final other in _list)
                    other.id == saved.id ? saved : other,
                ],
        ),
      );
      return true;
    } on Exception {
      return false;
    }
  }

  /// Where the exercise was, for [restore]; null if it could not be deleted.
  Future<int?> delete(int id) async {
    final index = _list.indexWhere((exercise) => exercise.id == id);
    if (index < 0) return null;
    emit(Loaded([..._list]..removeAt(index)));
    return await _keep(() => _repository.delete(id)) ? index : null;
  }

  /// Brings a deleted exercise back to [index]. Its row is gone, so it returns
  /// as a new one that is then moved into place.
  Future<bool> restore(Exercise exercise, int index) => _keep(() async {
    final saved = await _repository.save(
      Exercise(name: exercise.name, plan: exercise.plan),
    );
    final list = [..._list]..insert(index.clamp(0, _list.length), saved);
    await _repository.reorder([for (final each in list) each.id!]);
    emit(Loaded(list));
  });

  Future<bool> move(int from, int to) {
    final list = [..._list];
    list.insert(to, list.removeAt(from));
    emit(Loaded(list));
    return _keep(() => _repository.reorder([for (final e in list) e.id!]));
  }

  Future<bool> _keep(Future<void> Function() change) async {
    try {
      await change();
      return true;
    } on Exception {
      await load();
      return false;
    }
  }
}
