import '../../../core/haptics/haptics.dart';
import '../domain/engine/workout_snapshot.dart';
import 'workout_cubit.dart';

/// What the hand should feel as [before] turns into [after], if anything.
///
/// Counted seconds and tempo reps are left to the voice. A rep that starts
/// because of a tap is not here either: that is [isNextAccepted], and since no
/// change of phase into a rep is felt, the two never double up.
HapticMoment? hapticFor(WorkoutState before, WorkoutState after) {
  if (after.isConfirmingStop && !before.isConfirmingStop) {
    return HapticMoment.stopQuestionOpens;
  }
  final from = before.snapshot.phase;
  final to = after.snapshot.phase;
  if (from == to) return null;
  return switch (to) {
    WorkoutPhase.holding => HapticMoment.holdStarts,
    WorkoutPhase.relaxing => HapticMoment.holdEnds,
    WorkoutPhase.setIntro => HapticMoment.setBegins,
    WorkoutPhase.complete => HapticMoment.workoutComplete,
    _ => null,
  };
}

/// Whether a press of "next" between these two moments did anything.
bool isNextAccepted(WorkoutSnapshot before, WorkoutSnapshot after) =>
    after.phase == WorkoutPhase.repIntro && after.rep == before.rep + 1;
