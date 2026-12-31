import 'package:sqflite/sqflite.dart';

import '../../workout/domain/engine/workout_plan.dart';
import '../domain/exercise.dart';
import '../domain/exercise_repository.dart';

final class SqfliteExerciseRepository implements ExerciseRepository {
  const SqfliteExerciseRepository(this._db);

  static const _table = 'exercises';

  final Database _db;

  @override
  Future<List<Exercise>> all() async {
    final rows = await _db.query(_table, orderBy: 'position, id');
    return rows.map(_fromRow).toList();
  }

  @override
  Future<Exercise> save(Exercise exercise) async {
    final id = exercise.id;
    if (id != null) {
      await _db.update(
        _table,
        _toRow(exercise),
        where: 'id = ?',
        whereArgs: [id],
      );
      return exercise;
    }
    return _db.transaction((txn) async {
      final last = Sqflite.firstIntValue(
        await txn.rawQuery('SELECT MAX(position) FROM $_table'),
      );
      final newId = await txn.insert(_table, {
        ..._toRow(exercise),
        'position': (last ?? -1) + 1,
      });
      return exercise.copyWith(id: newId);
    });
  }

  @override
  Future<void> delete(int id) =>
      _db.delete(_table, where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> reorder(List<int> idsInOrder) async {
    final batch = _db.batch();
    for (final (position, id) in idsInOrder.indexed) {
      batch.update(
        _table,
        {'position': position},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  static Map<String, Object?> _toRow(Exercise exercise) {
    final Exercise(:name, :plan) = exercise;
    final (hold, gap, pace) = switch (plan.style) {
      HoldStyle(:final seconds, :final autoAdvanceGapSeconds) => (
        seconds,
        autoAdvanceGapSeconds,
        null,
      ),
      TempoStyle(:final paceSeconds) => (null, null, paceSeconds),
    };
    return {
      'name': name,
      'sets': plan.sets,
      'reps': plan.reps,
      'rest_seconds': plan.restSeconds,
      'hold_seconds': hold,
      'auto_gap_seconds': gap,
      'pace_seconds': pace,
    };
  }

  static Exercise _fromRow(Map<String, Object?> row) {
    final hold = row['hold_seconds'] as int?;
    return Exercise(
      id: row['id']! as int,
      name: row['name']! as String,
      plan: WorkoutPlan(
        sets: row['sets']! as int,
        reps: row['reps']! as int,
        restSeconds: row['rest_seconds']! as int,
        style: hold != null
            ? HoldStyle(
                seconds: hold,
                autoAdvanceGapSeconds: row['auto_gap_seconds'] as int?,
              )
            : TempoStyle(paceSeconds: row['pace_seconds']! as int),
      ),
    );
  }
}
