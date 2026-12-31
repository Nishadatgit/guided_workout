import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/exercises/domain/exercise.dart';
import 'package:holdfast/features/history/domain/session_record.dart';
import 'package:holdfast/features/settings/domain/app_settings.dart';
import 'package:holdfast/features/settings/presentation/settings_screen.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/domain/engine/workout_snapshot.dart';
import 'package:holdfast/features/workout/domain/workout_command.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// Runs every screen with the largest content in every shape it must fit. An
/// overflow fails the test by itself.
void main() {
  setUpAll(loadAppFont);

  const sizes = [
    Size(320, 568),
    Size(568, 320),
    Size(360, 800),
    Size(800, 360),
    Size(800, 1280),
    Size(1280, 800),
  ];
  const largest = WorkoutPlan(
    sets: WorkoutLimits.maxSets,
    reps: WorkoutLimits.maxReps,
    restSeconds: WorkoutLimits.maxRestSeconds,
    style: HoldStyle(
      seconds: WorkoutLimits.maxHoldSeconds,
      autoAdvanceGapSeconds: WorkoutLimits.maxGapSeconds,
    ),
  );

  for (final size in sizes) {
    for (final scale in [1.0, 2.0]) {
      for (final brightness in Brightness.values) {
        final name =
            '${size.width.round()}x${size.height.round()} '
            'at ${scale}x, ${brightness.name}';

        testWidgets('lists, editor and settings fit $name', (tester) async {
          setScreen(tester, size);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final app = AppHarness(
            settings: AppSettings(
              themeMode: brightness == Brightness.light
                  ? AppThemeMode.light
                  : AppThemeMode.dark,
            ),
            exercises: const [
              Exercise(
                name: 'Extraordinarily long hamstring stretches',
                plan: largest,
              ),
            ],
          );
          await app.history.add(
            SessionRecord(
              exerciseName: 'Extraordinarily long hamstring stretches',
              finishedAt: DateTime.now(),
              sets: 20,
              repsPerSet: 50,
              completedReps: 999,
            ),
          );
          await app.pump(tester);
          await tester.tap(find.textContaining('Extraordinarily').first);
          await tester.pumpAndSettle();
          expect(find.text(en.saveExercise), findsOneWidget);
          await tester.tap(find.bySemanticsLabel(en.close));
          await tester.pumpAndSettle();
          await goTo(tester, en.historyTitle);
          await goTo(tester, en.settingsTitle);
          final list = find.descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          );
          await tester.scrollUntilVisible(
            find.text(en.appLanguage),
            100,
            scrollable: list.first,
          );
          await tester.tap(find.text(en.appLanguage));
          await tester.pumpAndSettle();
        });

        testWidgets('the workout fits $name', (tester) async {
          setScreen(tester, size);
          final workout = WorkoutHarness(tester);
          await workout.open(
            plan: const WorkoutPlan(
              sets: WorkoutLimits.maxSets,
              reps: WorkoutLimits.maxReps,
              restSeconds: 0,
              style: HoldStyle(seconds: WorkoutLimits.maxHoldSeconds),
            ),
            brightness: brightness,
            textScale: scale,
          );
          WorkoutSnapshot now() => workout.cubit.state.snapshot;
          final screen = Offset.zero & size;
          for (final number in [8, 88, 108]) {
            await workout.runUntil(
              () =>
                  now().phase == WorkoutPhase.holding && now().number == number,
            );
            await workout.run(const Duration(milliseconds: 500));
            for (final digit in {...'$number'.split('')}) {
              final boxes = find.text(digit).evaluate();
              for (final box in boxes) {
                final render = box.renderObject! as RenderBox;
                final rect = render.localToGlobal(Offset.zero) & render.size;
                expect(screen.expandToInclude(rect), screen, reason: '$number');
              }
            }
          }
          await workout.runUntil(() => now().phase == WorkoutPhase.waiting);
          workout.cubit.dispatch(WorkoutCommand.stop);
          await workout.run(const Duration(seconds: 1));
          workout.cubit.dispatch(WorkoutCommand.confirmStop);
          await workout.run(const Duration(seconds: 2));
          expect(find.text(en.done), findsOneWidget);
          await workout.close();
        });
      }
    }
  }
}
