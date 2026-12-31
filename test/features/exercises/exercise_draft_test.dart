import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/exercises/presentation/exercise_draft.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';

void main() {
  test('long ranges step in fives, but by one near zero', () {
    List<int> walk(int from, int direction, int steps) {
      final values = [from];
      for (var i = 0; i < steps; i++) {
        values.add(PlanField.hold.step(values.last, direction));
      }
      return values;
    }

    expect(walk(3, 1, 4), [3, 4, 5, 10, 15]);
    expect(walk(15, -1, 4), [15, 10, 5, 4, 3]);
    expect(PlanField.hold.step(12, 1), 15);
    expect(PlanField.hold.step(12, -1), 10);
    expect(PlanField.hold.step(120, 1), 120);
    expect(PlanField.rest.step(0, -1), 0);
  });

  test('switching style and back loses nothing', () {
    const plan = WorkoutPlan(
      sets: 2,
      reps: 3,
      restSeconds: 0,
      style: HoldStyle(seconds: 45, autoAdvanceGapSeconds: 9),
    );
    final draft = ExerciseDraft.of(plan).withStyle(isTempo: true);
    expect(draft.plan.style, isA<TempoStyle>());
    expect(draft.withStyle(isTempo: false).plan, plan);
  });

  test('the estimate counts work, waiting and rests', () {
    const plan = WorkoutPlan(
      sets: 3,
      reps: 10,
      restSeconds: 60,
      style: TempoStyle(paceSeconds: 3),
    );
    final minutes = estimateDuration(plan).inSeconds / 60;
    expect(minutes, closeTo(3.6, .1));
  });
}
