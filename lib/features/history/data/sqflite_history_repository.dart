import 'package:sqflite/sqflite.dart';

import '../domain/history_repository.dart';
import '../domain/session_record.dart';

final class SqfliteHistoryRepository implements HistoryRepository {
  const SqfliteHistoryRepository(this._db);

  static const _table = 'sessions';

  final Database _db;

  @override
  Future<List<SessionRecord>> all() async {
    final rows = await _db.query(_table, orderBy: 'finished_at DESC, id DESC');
    return [
      for (final row in rows)
        SessionRecord(
          id: row['id']! as int,
          exerciseName: row['exercise_name']! as String,
          finishedAt: DateTime.fromMillisecondsSinceEpoch(
            row['finished_at']! as int,
          ),
          sets: row['sets']! as int,
          repsPerSet: row['reps_per_set']! as int,
          completedReps: row['completed_reps']! as int,
        ),
    ];
  }

  @override
  Future<void> add(SessionRecord record) => _db.insert(_table, {
    'exercise_name': record.exerciseName,
    'finished_at': record.finishedAt.millisecondsSinceEpoch,
    'sets': record.sets,
    'reps_per_set': record.repsPerSet,
    'completed_reps': record.completedReps,
  });

  @override
  Future<void> delete(int id) =>
      _db.delete(_table, where: 'id = ?', whereArgs: [id]);
}
