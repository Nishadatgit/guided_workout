import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/core/haptics/haptics.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/domain/engine/workout_snapshot.dart';
import 'package:holdfast/features/workout/presentation/workout_cubit.dart';
import 'package:holdfast/features/workout/presentation/workout_haptics.dart';

import '../../support/app_harness.dart';
import '../../support/engine_harness.dart';

void main() {
  /// Everything felt over a whole workout that is never kept waiting.
  List<(WorkoutPhase, HapticMoment)> feel(WorkoutPlan plan) {
    final harness = EngineHarness(plan);
    final felt = <(WorkoutPhase, HapticMoment)>[];
    var last = WorkoutState(snapshot: harness.snapshot);
    void look() {
      final now = WorkoutState(snapshot: harness.snapshot);
      if (hapticFor(last, now) case final moment?) {
        felt.add((now.snapshot.phase, moment));
      }
      last = now;
    }

    harness.run(harness.engine.start);
    while (!harness.snapshot.isFinished) {
      look();
      if (harness.snapshot.phase == WorkoutPhase.waiting) {
        harness.run(harness.engine.next);
      } else {
        harness.elapse(const Duration(milliseconds: 100));
      }
    }
    look();
    return felt;
  }

  const set = (WorkoutPhase.setIntro, HapticMoment.setBegins);
  const start = (WorkoutPhase.holding, HapticMoment.holdStarts);
  const end = (WorkoutPhase.relaxing, HapticMoment.holdEnds);
  const complete = (WorkoutPhase.complete, HapticMoment.workoutComplete);

  test('a hold is felt at its two ends, and never in between', () {
    const plan = WorkoutPlan(
      sets: 2,
      reps: 2,
      restSeconds: 10,
      style: HoldStyle(seconds: 5),
    );
    expect(feel(plan), [
      ...[set, start, end, start, end],
      ...[set, start, end, start, end],
      complete,
    ]);
  });

  test('tempo reps are not felt', () {
    const plan = WorkoutPlan(
      sets: 2,
      reps: 10,
      restSeconds: 10,
      style: TempoStyle(paceSeconds: 1),
    );
    expect(feel(plan), [set, set, complete]);
  });

  test('the stop question is felt when it opens, not when it closes', () {
    final snapshot = EngineHarness(hold).snapshot;
    final running = WorkoutState(snapshot: snapshot);
    final asking = WorkoutState(snapshot: snapshot, isConfirmingStop: true);
    expect(hapticFor(running, asking), HapticMoment.stopQuestionOpens);
    expect(hapticFor(asking, running), isNull);
  });

  testWidgets('each moment has its own feel, and off means off', (
    tester,
  ) async {
    final felt = recordHaptics(tester);
    var isEnabled = true;
    final haptics = Haptics(isEnabled: () => isEnabled);
    const expected = {
      HapticMoment.holdStarts: 'mediumImpact',
      HapticMoment.holdEnds: 'heavyImpact',
      HapticMoment.setBegins: 'lightImpact',
      HapticMoment.workoutComplete: 'successNotification',
      HapticMoment.stopQuestionOpens: 'lightImpact',
      HapticMoment.nextAccepted: 'lightImpact',
      HapticMoment.selection: 'selectionClick',
    };
    expect(expected.keys, HapticMoment.values);
    expected.keys.forEach(haptics.play);
    expect(felt, expected.values);

    felt.clear();
    isEnabled = false;
    HapticMoment.values.forEach(haptics.play);
    expect(felt, isEmpty);
  });
}
