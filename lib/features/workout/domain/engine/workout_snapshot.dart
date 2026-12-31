enum WorkoutPhase {
  idle,
  ready,
  countdown,
  setIntro,
  repIntro,
  holding,
  relaxing,

  /// Manual mode, between reps, until the user says next.
  waiting,

  /// Auto mode, between reps.
  gap,
  tempoRep,
  resting,
  complete,
  stopped;

  bool get isFinished => this == complete || this == stopped;
}

/// Everything a screen or lock-screen control needs to draw one instant.
final class WorkoutSnapshot {
  const WorkoutSnapshot({
    required this.phase,
    required this.isPaused,
    required this.set,
    required this.sets,
    required this.rep,
    required this.reps,
    required this.number,
    required this.elapsed,
    required this.duration,
    required this.completedReps,
    required this.canGoNext,
    required this.canRepeat,
  });

  final WorkoutPhase phase;
  final bool isPaused;

  /// 1-based. During a rest these still name the set and rep just finished.
  final int set;
  final int sets;
  final int rep;
  final int reps;

  /// The number to show largest, in step with the voice: seconds held, seconds
  /// of rest left, or the tempo rep. Null when the phase has none.
  final int? number;

  /// Position within the phase, and its length. The length is null when the
  /// phase ends only on a command.
  final Duration elapsed;
  final Duration? duration;

  final int completedReps;
  final bool canGoNext;
  final bool canRepeat;

  int get completedSets => completedReps ~/ reps;
  bool get canSkipRest => phase == WorkoutPhase.resting;
  bool get isFinished => phase.isFinished;
}
