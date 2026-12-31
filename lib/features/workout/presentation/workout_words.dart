import '../../../l10n/app_localizations.dart';
import '../domain/engine/workout_snapshot.dart';
import '../domain/workout_host.dart';

/// The one word that says what to do now. Empty once the workout is over.
String stateWord(AppLocalizations l10n, WorkoutSnapshot snapshot) {
  if (snapshot.isPaused) return l10n.statePaused;
  return switch (snapshot.phase) {
    WorkoutPhase.idle ||
    WorkoutPhase.ready ||
    WorkoutPhase.countdown => l10n.stateGetReady,
    WorkoutPhase.setIntro => l10n.stateSet(snapshot.set),
    WorkoutPhase.repIntro => l10n.stateRep(snapshot.rep),
    WorkoutPhase.holding => l10n.stateHold,
    WorkoutPhase.relaxing || WorkoutPhase.gap => l10n.stateRelax,
    WorkoutPhase.waiting => l10n.stateReady,
    WorkoutPhase.tempoRep => l10n.stateTempo,
    WorkoutPhase.resting => l10n.stateRest,
    WorkoutPhase.complete || WorkoutPhase.stopped => '',
  };
}

String positionText(AppLocalizations l10n, WorkoutSnapshot snapshot) => l10n
    .workoutPosition(snapshot.set, snapshot.sets, snapshot.rep, snapshot.reps);

/// What the lock screen says. No seconds: they would redraw the notification
/// all through a hold.
WorkoutStatus lockScreenStatus(
  AppLocalizations l10n,
  String exerciseName,
  WorkoutSnapshot snapshot,
) => WorkoutStatus(
  title: exerciseName,
  detail: snapshot.isFinished
      ? l10n.workoutComplete
      : l10n.lockScreenDetail(
          stateWord(l10n, snapshot),
          positionText(l10n, snapshot),
        ),
  isPaused: snapshot.isPaused,
  canGoNext: snapshot.canGoNext,
  canSkipRest: snapshot.canSkipRest,
);
