import 'engine/workout_snapshot.dart';

/// Everything a user can ask of a running workout.
enum WorkoutCommand {
  next,
  pause,
  resume,
  repeatRep,
  skipRest,

  /// Asks to stop. The workout pauses until [confirmStop] or [cancelStop].
  stop,
  confirmStop,
  cancelStop,

  /// The one button on a wired headset, or play/pause on wireless ones. What
  /// it means depends on the moment; see [resolvePrimary].
  primary,
}

/// The single way into a running workout. Taps, headset buttons and the lock
/// screen all go through here, and a speech recogniser can too.
abstract interface class WorkoutCommandSink {
  void dispatch(WorkoutCommand command);
}

/// Turns a contextual button press into a definite command. "Next" wins
/// whenever a rep is waiting, because that is when the phone is out of reach.
WorkoutCommand? resolvePrimary(WorkoutSnapshot snapshot) {
  if (snapshot.isFinished) return null;
  if (snapshot.isPaused) return WorkoutCommand.resume;
  if (snapshot.canGoNext) return WorkoutCommand.next;
  return WorkoutCommand.pause;
}
