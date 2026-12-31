import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/core/data/app_database.dart';
import 'package:holdfast/features/exercises/data/sqflite_exercise_repository.dart';
import 'package:holdfast/features/exercises/domain/exercise.dart';
import 'package:holdfast/features/history/data/sqflite_history_repository.dart';
import 'package:holdfast/features/history/domain/session_record.dart';
import 'package:holdfast/features/settings/data/preferences_settings_repository.dart';
import 'package:holdfast/features/settings/domain/app_settings.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Exercise exercise(String name, RepStyle style) => Exercise(
  name: name,
  plan: WorkoutPlan(sets: 2, reps: 3, restSeconds: 30, style: style),
);

void main() {
  sqfliteFfiInit();
  late Database db;
  setUp(
    () async => db = await openAppDatabase(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    ),
  );
  tearDown(() => db.close());

  group('exercises', () {
    late SqfliteExerciseRepository repository;
    setUp(() => repository = SqfliteExerciseRepository(db));

    test('every rep type survives saving', () async {
      final saved = [
        for (final (i, style) in const [
          HoldStyle(seconds: 10),
          HoldStyle(seconds: 90, autoAdvanceGapSeconds: 5),
          TempoStyle(paceSeconds: 3),
        ].indexed)
          await repository.save(exercise('Exercise $i', style)),
      ];
      expect(await repository.all(), saved);
    });

    test('editing can change the rep type and keeps the place', () async {
      final first = await repository.save(
        exercise('A', const HoldStyle(seconds: 10, autoAdvanceGapSeconds: 4)),
      );
      final second = await repository.save(
        exercise('B', const HoldStyle(seconds: 10)),
      );
      final edited = exercise(
        'C',
        const TempoStyle(paceSeconds: 2),
      ).copyWith(id: first.id);
      await repository.save(edited);
      expect(await repository.all(), [edited, second]);
    });

    test('order and deletion stick, and new ones go last', () async {
      Future<int> add(String name) async =>
          (await repository.save(exercise(name, const HoldStyle(seconds: 5))))
              .id!;
      final [a, b, c] = [await add('A'), await add('B'), await add('C')];
      await repository.reorder([c, a, b]);
      await repository.delete(a);
      await add('D');
      expect((await repository.all()).map((e) => e.name), ['C', 'B', 'D']);
    });
  });

  test('history lists the newest first', () async {
    final repository = SqfliteHistoryRepository(db);
    SessionRecord at(int day) => SessionRecord(
      exerciseName: 'Day $day',
      finishedAt: DateTime(2026, 12, day, 18, 30),
      sets: 2,
      repsPerSet: 3,
      completedReps: 5,
    );
    await repository.add(at(1));
    await repository.add(at(3));
    await repository.add(at(2));
    final all = await repository.all();
    expect(all.map((r) => r.exerciseName), ['Day 3', 'Day 2', 'Day 1']);
    expect(all.first.finishedAt, DateTime(2026, 12, 3, 18, 30));
    expect(all.first.completedSets, 1);
    expect(all.first.isComplete, isFalse);
    await repository.delete(all.first.id!);
    expect(await repository.all(), hasLength(2));
  });

  test('settings survive a restart, and can go back to the phone', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final repository = await PreferencesSettingsRepository.open();
    expect(repository.load(), const AppSettings());
    const changed = AppSettings(
      themeMode: AppThemeMode.dark,
      languageCode: 'ml',
      voicePackId: 'en',
      keepScreenOn: false,
      haptics: false,
      playAlongsideMusic: false,
    );
    await repository.save(changed);
    expect((await PreferencesSettingsRepository.open()).load(), changed);
    await repository.save(changed.copyWith(languageCode: () => null));
    expect(repository.load().languageCode, isNull);
  });
}
