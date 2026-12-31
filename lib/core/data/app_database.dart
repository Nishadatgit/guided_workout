import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the app's one database. [factory] and [path] are replaceable in tests.
Future<Database> openAppDatabase({
  DatabaseFactory? factory,
  String? path,
}) async {
  final databases = factory ?? databaseFactory;
  return databases.openDatabase(
    path ?? p.join(await databases.getDatabasesPath(), 'holdfast.db'),
    options: OpenDatabaseOptions(version: 1, onCreate: _create),
  );
}

Future<void> _create(Database db, int version) async {
  await db.execute('''
    CREATE TABLE exercises (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      position INTEGER NOT NULL,
      name TEXT NOT NULL,
      sets INTEGER NOT NULL,
      reps INTEGER NOT NULL,
      rest_seconds INTEGER NOT NULL,
      hold_seconds INTEGER,
      auto_gap_seconds INTEGER,
      pace_seconds INTEGER,
      CHECK ((hold_seconds IS NULL) <> (pace_seconds IS NULL))
    )
  ''');
  // Holds its own copy of the name, so history outlives its exercise.
  await db.execute('''
    CREATE TABLE sessions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      exercise_name TEXT NOT NULL,
      finished_at INTEGER NOT NULL,
      sets INTEGER NOT NULL,
      reps_per_set INTEGER NOT NULL,
      completed_reps INTEGER NOT NULL
    )
  ''');
}
