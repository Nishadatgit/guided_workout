import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/core/theme/ambient_palette.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/domain/engine/workout_snapshot.dart';
import 'package:holdfast/features/workout/presentation/workout_motion.dart';

import '../../support/app_harness.dart';
import '../../support/engine_harness.dart';

const _hold = AmbientLook(AmbientMood.hold, Brightness.light);
const _wait = AmbientLook(AmbientMood.wait, Brightness.light);

void main() {
  test('a hold deepens and a rest eases off', () {
    final harness = EngineHarness(
      const WorkoutPlan(
        sets: 2,
        reps: 1,
        restSeconds: 20,
        style: HoldStyle(seconds: 10),
      ),
    );
    double energy() => ambientEnergy(harness.snapshot, hold.style, breath: 0);
    harness
      ..run(harness.engine.start)
      ..runTo(WorkoutPhase.holding);
    expect(energy(), 0);
    harness.elapseSeconds(5);
    expect(energy(), closeTo(.5, .001));
    harness.elapseSeconds(5);
    expect(energy(), 1);
    harness.runTo(WorkoutPhase.resting);
    expect(energy(), 1);
    harness.elapseSeconds(10);
    expect(energy(), closeTo(.5, .001));
  });

  test('tempo steps up with each rep, not within one', () {
    final harness = EngineHarness(tempo);
    double energy() => ambientEnergy(harness.snapshot, tempo.style, breath: 0);
    harness
      ..run(harness.engine.start)
      ..runTo(WorkoutPhase.tempoRep);
    expect(energy(), 1 / 8);
    harness.elapseSeconds(2);
    expect(energy(), 1 / 8);
    harness.elapseSeconds(1);
    expect(energy(), 2 / 8);
  });

  late EngineHarness harness;
  late WorkoutMotion motion;

  void midHold(WidgetTester tester) {
    harness = EngineHarness(hold);
    harness
      ..run(harness.engine.start)
      ..runTo(WorkoutPhase.holding)
      ..elapseSeconds(4.5);
    motion = WorkoutMotion(
      vsync: tester,
      read: () => harness.snapshot,
      style: hold.style,
      look: _hold,
    );
  }

  Future<void> run(WidgetTester tester, int frames) async {
    for (var i = 0; i < frames; i++) {
      harness.elapse(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('a rep stands still through a pause and the lead after it', (
    tester,
  ) async {
    midHold(tester);
    motion.update(look: _hold, isReduced: false);
    harness.run(harness.engine.pause);
    await run(tester, 200);
    expect(motion.reps.value.progress, closeTo(.45, .001));

    harness.run(harness.engine.resume);
    await run(tester, 40);
    expect(motion.reps.value.progress, closeTo(.45, .001));
    await run(tester, 60);
    expect(motion.reps.value.progress, closeTo(.55, .01));
    motion.dispose();
  });

  testWidgets('the colours all but stop while paused', (tester) async {
    midHold(tester);
    motion.update(look: _hold, isReduced: false);
    await tester.pump();
    final start = motion.flow;
    await run(tester, 50);
    final running = motion.flow - start;
    harness.run(harness.engine.pause);
    await run(tester, 50);
    final paused = motion.flow - start - running;
    expect(paused / running, closeTo(.11, .02));
    motion.dispose();
  });

  testWidgets('with reduced motion the field changes only with the state', (
    tester,
  ) async {
    midHold(tester);
    var paints = 0;
    motion
      ..addListener(() => paints++)
      ..update(look: _hold, isReduced: true);
    final (flow, energy) = (motion.flow, motion.energy);
    paints = 0;
    await run(tester, 50);
    expect(paints, 0);
    expect((motion.flow, motion.energy), (flow, energy));
    expect(motion.reps.value.progress, greaterThan(.5), reason: 'still counts');

    harness.runTo(WorkoutPhase.waiting);
    motion.update(look: _wait, isReduced: true);
    expect(paints, 1);
    expect((motion.wash.to, motion.wash.isRunning), (_wait, false));
    await run(tester, 2);
    expect(tester.hasRunningAnimations, isFalse);
    motion.dispose();
  });
}
