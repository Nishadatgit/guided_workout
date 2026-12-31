import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/exercises/domain/exercise.dart';
import 'package:holdfast/features/exercises/presentation/number_stepper.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  Finder plus(String field) => find.bySemanticsLabel(en.stepMore(field));
  Finder minus(String field) => find.bySemanticsLabel(en.stepLess(field));

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) =>
      tap(tester, find.text(en.saveExercise));

  testWidgets('an empty list invites the first exercise', (tester) async {
    await AppHarness(exercises: []).pump(tester);
    expect(find.text(en.emptyExercisesTitle), findsOneWidget);
  });

  testWidgets('a list that cannot be read can be tried again', (tester) async {
    final app = AppHarness();
    app.exercises.isBroken = true;
    await app.pump(tester);
    expect(find.text(en.exercisesLoadFailed), findsOneWidget);
    app.exercises.isBroken = false;
    await tap(tester, find.text(en.tryAgain));
    expect(find.text('Side plank'), findsOneWidget);
  });

  testWidgets('creates an exercise, once it has a name', (tester) async {
    final app = AppHarness(exercises: []);
    await app.pump(tester);
    await tap(tester, find.text(en.newExercise));
    await save(tester);
    expect(find.text(en.nameMissing), findsOneWidget);
    expect(app.exercises.stored, isEmpty);

    await tester.enterText(find.byType(TextField), '  Dead hang ');
    await tap(tester, plus(en.fieldSets));
    await save(tester);
    expect(
      app.exercises.stored.single,
      const Exercise(
        id: 1,
        name: 'Dead hang',
        plan: WorkoutPlan(
          sets: 4,
          reps: 5,
          restSeconds: 30,
          style: HoldStyle(seconds: 10),
        ),
      ),
    );
    expect(find.text('Dead hang'), findsOneWidget);
    expect(find.text(en.saveExercise), findsNothing);
  });

  testWidgets('edits a hold into a tempo exercise and back', (tester) async {
    final app = AppHarness();
    await app.pump(tester);
    await tap(tester, find.text('Hamstring stretch'));
    await tap(tester, find.text(en.styleTempo));
    expect(plus(en.fieldHold), findsNothing);
    await tap(tester, plus(en.fieldPace));
    await save(tester);
    expect(
      app.exercises.stored.first.plan.style,
      const TempoStyle(paceSeconds: 4),
    );

    await tap(tester, find.text('Hamstring stretch'));
    expect(plus(en.fieldPace), findsOneWidget);
    await tap(tester, find.text(en.styleHold));
    await tap(tester, find.text(en.advanceAuto));
    await tap(tester, minus(en.fieldGap));
    await save(tester);
    expect(
      app.exercises.stored.first.plan.style,
      const HoldStyle(seconds: 10, autoAdvanceGapSeconds: 4),
    );
  });

  testWidgets('a stepper repeats while held and stops at its limit', (
    tester,
  ) async {
    final app = AppHarness();
    await app.pump(tester);
    await tap(tester, find.text('Hamstring stretch'));
    final press = await tester.startGesture(
      tester.getCenter(plus(en.fieldSets)),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await press.up();
    await tester.pumpAndSettle();
    await save(tester);
    expect(app.exercises.stored.first.plan.sets, WorkoutLimits.maxSets);
  });

  testWidgets('a typed number is kept within its limits', (tester) async {
    final app = AppHarness();
    await app.pump(tester);
    await tap(tester, find.text('Hamstring stretch'));
    final holdRow = find.byWidgetPredicate(
      (w) => w is NumberStepper && w.label == en.fieldHold,
    );
    await tap(tester, find.descendant(of: holdRow, matching: find.text('10')));
    final input = find.descendant(
      of: holdRow,
      matching: find.byType(TextField),
    );
    await tester.enterText(input, '500');
    await save(tester);
    expect(
      app.exercises.stored.first.plan.style,
      const HoldStyle(seconds: WorkoutLimits.maxHoldSeconds),
    );
  });

  testWidgets('a failed save keeps what was typed', (tester) async {
    final app = AppHarness();
    await app.pump(tester);
    await tap(tester, find.text('Hamstring stretch'));
    await tester.enterText(find.byType(TextField), 'Calf stretch');
    app.exercises.isBroken = true;
    await save(tester);
    expect(find.text(en.exercisesSaveFailed), findsOneWidget);
    expect(find.text('Calf stretch'), findsOneWidget);
  });

  testWidgets('leaving with changes asks first', (tester) async {
    final app = AppHarness();
    await app.pump(tester);
    await tap(tester, find.text('Hamstring stretch'));
    await tap(tester, plus(en.fieldSets));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(en.discardTitle), findsOneWidget);
    await tap(tester, find.text(en.discardConfirm));
    expect(find.text(en.saveExercise), findsNothing);
    expect(app.exercises.stored.first.plan.sets, 2);
  });

  testWidgets('undoing a delete puts it back where it was', (tester) async {
    final app = AppHarness();
    await app.pump(tester);
    await tap(tester, find.text('Side plank'));
    await tap(tester, find.text(en.deleteExercise));
    expect(app.exercises.names, ['Hamstring stretch', 'Slow squats']);
    expect(find.text(en.exerciseDeleted('Side plank')), findsOneWidget);

    await tap(tester, find.text(en.undo));
    const order = ['Hamstring stretch', 'Side plank', 'Slow squats'];
    expect(app.exercises.names, order);
    final tops = [
      for (final name in order) tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('dragging the handle reorders, and is felt twice', (
    tester,
  ) async {
    final felt = recordHaptics(tester);
    final app = AppHarness();
    await app.pump(tester);
    final row = tester.getRect(find.text('Hamstring stretch'));
    final drag = await tester.startGesture(
      Offset(row.left - 24, row.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 13));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(app.exercises.names, [
      'Side plank',
      'Hamstring stretch',
      'Slow squats',
    ]);
    expect(felt, ['selectionClick', 'selectionClick']);
  });

  testWidgets('a long press on the row picks it up too', (tester) async {
    final app = AppHarness();
    await app.pump(tester);
    final drag = await tester.startGesture(
      tester.getCenter(find.text('Slow squats')),
    );
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, -25));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(app.exercises.names.first, 'Slow squats');
  });
}
