import 'package:flutter/foundation.dart';

import '../../workout/domain/engine/coaching_rules.dart';
import '../../workout/domain/engine/workout_plan.dart';

/// A number the editor can change, with its limits and starting value.
enum PlanField {
  sets(min: 1, max: WorkoutLimits.maxSets, initial: 3),
  reps(min: 1, max: WorkoutLimits.maxReps, initial: 5),
  hold(min: 1, max: WorkoutLimits.maxHoldSeconds, initial: 10, stride: 5),
  pace(min: 1, max: WorkoutLimits.maxPaceSeconds, initial: 3),
  gap(min: 1, max: WorkoutLimits.maxGapSeconds, initial: 5),
  rest(min: 0, max: WorkoutLimits.maxRestSeconds, initial: 30, stride: 5);

  const PlanField({
    required this.min,
    required this.max,
    required this.initial,
    this.stride = 1,
  });

  final int min;
  final int max;
  final int initial;
  final int stride;

  /// The next value up (1) or down (-1). Long ranges move between multiples of
  /// [stride], but one at a time near zero, where a second matters.
  int step(int value, int direction) {
    final isFine =
        stride == 1 || value < stride || (value == stride && direction < 0);
    final next = isFine
        ? value + direction
        : direction > 0
        ? (value ~/ stride + 1) * stride
        : ((value - 1) ~/ stride) * stride;
    return next.clamp(min, max);
  }
}

/// A plan being edited. Unlike [WorkoutPlan] it remembers the numbers of the
/// style that is not selected, so switching back and forth loses nothing.
@immutable
final class ExerciseDraft {
  const ExerciseDraft._(this._values, this.isTempo, this.isAuto);

  factory ExerciseDraft.blank() => ExerciseDraft._(
    {for (final field in PlanField.values) field: field.initial},
    false,
    false,
  );

  factory ExerciseDraft.of(WorkoutPlan plan) {
    final style = plan.style;
    final gap = style is HoldStyle ? style.autoAdvanceGapSeconds : null;
    return ExerciseDraft._(
      {
        for (final field in PlanField.values) field: field.initial,
        PlanField.sets: plan.sets,
        PlanField.reps: plan.reps,
        PlanField.rest: plan.restSeconds,
        PlanField.gap: ?gap,
        ...switch (style) {
          HoldStyle(:final seconds) => {PlanField.hold: seconds},
          TempoStyle(:final paceSeconds) => {PlanField.pace: paceSeconds},
        },
      },
      style is TempoStyle,
      gap != null,
    );
  }

  final Map<PlanField, int> _values;
  final bool isTempo;

  /// Whether reps follow one another without being asked for.
  final bool isAuto;

  int operator [](PlanField field) => _values[field]!;

  ExerciseDraft withValue(PlanField field, int value) => ExerciseDraft._(
    {..._values, field: value.clamp(field.min, field.max)},
    isTempo,
    isAuto,
  );

  ExerciseDraft withStyle({bool? isTempo, bool? isAuto}) =>
      ExerciseDraft._(_values, isTempo ?? this.isTempo, isAuto ?? this.isAuto);

  WorkoutPlan get plan => WorkoutPlan(
    sets: this[PlanField.sets],
    reps: this[PlanField.reps],
    restSeconds: this[PlanField.rest],
    style: isTempo
        ? TempoStyle(paceSeconds: this[PlanField.pace])
        : HoldStyle(
            seconds: this[PlanField.hold],
            autoAdvanceGapSeconds: isAuto ? this[PlanField.gap] : null,
          ),
  );
}

/// Roughly how long [plan] takes, at the standard pace.
Duration estimateDuration(WorkoutPlan plan) {
  const timings = CueTimings();
  // How long people tend to take before they ask for the next rep.
  const pondering = Duration(seconds: 3);
  const second = Duration(seconds: 1);
  final set = switch (plan.style) {
    TempoStyle(:final paceSeconds) => second * paceSeconds * plan.reps,
    HoldStyle(:final seconds, :final autoAdvanceGapSeconds) =>
      (timings.repIntro + second * seconds + timings.holdTail) * plan.reps +
          (autoAdvanceGapSeconds == null
                  ? timings.relax + pondering
                  : second * autoAdvanceGapSeconds) *
              (plan.reps - 1) +
          timings.relax,
  };
  return timings.getReady +
      second * 3 +
      (timings.setIntro + set) * plan.sets +
      second * plan.restSeconds * (plan.sets - 1);
}
