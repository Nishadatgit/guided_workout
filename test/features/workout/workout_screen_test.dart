import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/workout/domain/cue_speaker.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/domain/engine/workout_snapshot.dart';
import 'package:holdfast/features/workout/domain/workout_command.dart';
import 'package:holdfast/features/workout/presentation/ambient_field.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const short = WorkoutPlan(
  sets: 1,
  reps: 2,
  restSeconds: 0,
  style: HoldStyle(seconds: 2),
);

void main() {
  late WorkoutHarness workout;

  WorkoutSnapshot now() => workout.cubit.state.snapshot;
  Future<void> reach(WorkoutPhase phase) =>
      workout.runUntil(() => now().phase == phase);

  void workoutTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        workout = WorkoutHarness(tester);
        await body(tester);
        await workout.close();
      });

  workoutTest('names each moment', (tester) async {
    await workout.open();
    expect(find.text(en.stateGetReady), findsOneWidget);
    await reach(WorkoutPhase.holding);
    await workout.runUntil(() => now().number == 3);
    await workout.run(const Duration(milliseconds: 600));
    expect(find.text(en.stateHold), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await reach(WorkoutPhase.relaxing);
    await workout.run(const Duration(milliseconds: 600));
    expect(find.text(en.stateRelax), findsOneWidget);
    await reach(WorkoutPhase.waiting);
    await workout.run(const Duration(milliseconds: 600));
    expect(find.text(en.stateReady), findsOneWidget);
    expect(find.text(en.tapAnywhere), findsOneWidget);
  });

  workoutTest('shows the first moment while the voice is prepared', (
    tester,
  ) async {
    workout.speaker.preparation = Completer();
    await workout.open();
    expect(now().phase, WorkoutPhase.idle);
    expect(find.text(en.stateGetReady), findsOneWidget);
    await tester.binding.handlePopRoute();
    await workout.run(const Duration(seconds: 1));
    expect(find.text('home'), findsOneWidget);
    workout.speaker.preparation!.complete();
  });

  workoutTest('a workout that cannot start says so and lets you out', (
    tester,
  ) async {
    workout.speaker.isBroken = true;
    await workout.open();
    expect(tester.takeException(), isStateError);
    expect(find.text(en.startFailedTitle), findsOneWidget);
    await tester.tap(find.text(en.backToExercises));
    await workout.run(const Duration(seconds: 1));
    expect(find.text(en.startFailedTitle), findsNothing);
  });

  workoutTest('a tap anywhere starts the next rep, and is felt once', (
    tester,
  ) async {
    final felt = recordHaptics(tester);
    await workout.open(plan: short);
    await reach(WorkoutPhase.holding);
    await tester.tapAt(const Offset(60, 300));
    expect(now().rep, 1, reason: 'nothing is waiting yet');
    await reach(WorkoutPhase.waiting);
    await workout.run(const Duration(seconds: 1));
    felt.clear();
    await tester.tapAt(const Offset(60, 300));
    await tester.tapAt(const Offset(60, 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect((now().rep, now().phase), (2, WorkoutPhase.repIntro));
    expect(felt, ['lightImpact']);
  });

  workoutTest('the controls work the workout', (tester) async {
    await workout.open(plan: tempo);
    await reach(WorkoutPhase.tempoRep);
    await tester.tap(find.bySemanticsLabel(en.pause));
    await workout.run(const Duration(milliseconds: 500));
    expect(now().isPaused, isTrue);
    expect(find.text(en.statePaused), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(en.resume));
    await reach(WorkoutPhase.resting);
    await workout.run(const Duration(milliseconds: 500));
    expect(find.text('60'), findsNothing, reason: 'digits are apart');
    await tester.tap(find.bySemanticsLabel(en.skipRest));
    await tester.pump();
    expect((now().set, now().phase), (2, WorkoutPhase.setIntro));
  });

  workoutTest('back asks, back again carries on, and never leaves', (
    tester,
  ) async {
    await workout.open();
    await reach(WorkoutPhase.holding);
    await tester.binding.handlePopRoute();
    await workout.run(const Duration(milliseconds: 800));
    expect(workout.cubit.state.isConfirmingStop, isTrue);
    expect(find.text(en.stopLosesNothing).hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await workout.run(const Duration(milliseconds: 800));
    expect(workout.cubit.state.isConfirmingStop, isFalse);
    expect(now().isPaused, isFalse);
    expect(find.text(en.stopLosesNothing).hitTestable(), findsNothing);
  });

  workoutTest('a touch beside the question means keep going', (tester) async {
    await workout.open();
    await reach(WorkoutPhase.holding);
    await tester.tap(find.bySemanticsLabel(en.stopWorkout).first);
    await workout.run(const Duration(milliseconds: 800));
    expect(workout.cubit.state.isConfirmingStop, isTrue);
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    expect(workout.cubit.state.isConfirmingStop, isFalse);
  });

  workoutTest('stopping with nothing done goes straight back', (tester) async {
    await workout.open();
    await reach(WorkoutPhase.holding);
    await tester.binding.handlePopRoute();
    await workout.run(const Duration(milliseconds: 800));
    await tester.tap(find.text(en.stopWorkout));
    await workout.run(const Duration(seconds: 1));
    expect(find.text('home'), findsOneWidget);
    expect(find.text(en.stoppedEarly), findsNothing);
    expect(workout.history.records, isEmpty);
  });

  workoutTest('stopping part-way shows and keeps what was done', (
    tester,
  ) async {
    await workout.open();
    await reach(WorkoutPhase.waiting);
    workout.cubit.dispatch(WorkoutCommand.stop);
    await workout.run(const Duration(milliseconds: 800));
    expect(find.text(en.stopKeeps(1)), findsOneWidget);
    await tester.tap(find.text(en.stopWorkout));
    await workout.run(const Duration(seconds: 2));
    expect(find.text(en.stoppedEarly), findsOneWidget);
    expect(find.text('1 of 6 reps of Hamstring stretch'), findsOneWidget);
  });

  workoutTest('finishing celebrates, and Done closes the screen', (
    tester,
  ) async {
    final felt = recordHaptics(tester);
    await workout.open(plan: short);
    await reach(WorkoutPhase.waiting);
    await workout.run(const Duration(seconds: 1));
    await tester.tapAt(const Offset(60, 300));
    await reach(WorkoutPhase.complete);
    await workout.run(const Duration(seconds: 2));
    expect(find.text(en.workoutComplete), findsOneWidget);
    expect(find.text('1 set, 2 reps of Hamstring stretch'), findsOneWidget);
    expect(felt.last, 'successNotification');
    await tester.tap(find.text(en.done));
    await workout.run(const Duration(seconds: 1));
    expect(find.text(en.workoutComplete), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  workoutTest('says why it paused, until it runs again', (tester) async {
    await workout.open();
    await reach(WorkoutPhase.holding);
    workout.speaker.interruptionsController.add(AudioInterruption.outputLost);
    await workout.run(const Duration(milliseconds: 500));
    expect(find.text(en.pausedByOutputLost), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(en.resume));
    await workout.run(const Duration(milliseconds: 500));
    expect(find.text(en.pausedByOutputLost), findsNothing);
    expect(find.text('Hamstring stretch'), findsOneWidget);
  });

  workoutTest('only the field repaints between two seconds', (tester) async {
    await workout.open();
    await reach(WorkoutPhase.holding);
    await workout.runUntil(() => now().number == 3);
    await workout.run(const Duration(milliseconds: 500));
    RenderRepaintBoundary boundaryOf(Finder finder) => tester.renderObject(
      find.ancestor(of: finder, matching: find.byType(RepaintBoundary)).first,
    );
    final field = tester.renderObject<RenderRepaintBoundary>(
      find
          .descendant(
            of: find.byType(AmbientField),
            matching: find.byType(RepaintBoundary),
          )
          .first,
    );
    final still = [
      boundaryOf(find.text('3')),
      boundaryOf(find.text(en.stateHold)),
      boundaryOf(find.bySemanticsLabel(en.pause)),
    ];
    for (final each in [field, ...still]) {
      each.debugResetMetrics();
    }
    await workout.run(const Duration(milliseconds: 300));
    expect(field.debugAsymmetricPaintCount, 6);
    for (final each in still) {
      expect(each.debugAsymmetricPaintCount, 0);
      expect(each.debugSymmetricPaintCount, 0);
    }
  });

  workoutTest('nothing is drawn while the app is hidden', (tester) async {
    await workout.open();
    await reach(WorkoutPhase.waiting);
    await workout.run(const Duration(seconds: 1));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  workoutTest('with reduced motion nothing breathes while it waits', (
    tester,
  ) async {
    await workout.open(plan: short, isReduced: true);
    await reach(WorkoutPhase.waiting);
    await workout.run(const Duration(seconds: 1));
    expect(find.text(en.stateReady), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  workoutTest('the lock screen hears about the state, not the seconds', (
    tester,
  ) async {
    await workout.open();
    await workout.runUntil(() => now().number == 3 && now().canRepeat);
    final status = workout.host.status;
    expect(status!.title, 'Hamstring stretch');
    expect(status.detail, 'Hold · Set 1 of 2, rep 1 of 3');
    await workout.runUntil(() => now().number == 5);
    expect(workout.host.status, status);
  });
}
