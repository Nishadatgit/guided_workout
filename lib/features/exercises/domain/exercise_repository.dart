import 'exercise.dart';

abstract interface class ExerciseRepository {
  /// In the user's order.
  Future<List<Exercise>> all();

  /// Inserts at the end when the exercise has no id, otherwise updates it.
  Future<Exercise> save(Exercise exercise);

  /// Past sessions of the exercise stay in the history.
  Future<void> delete(int id);

  Future<void> reorder(List<int> idsInOrder);
}
