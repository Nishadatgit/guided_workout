import 'cue.dart';

/// Limits shared by the editor, the engine and the clip list. Raising one means
/// adding clips, so they live in one place.
abstract final class WorkoutLimits {
  static const maxSets = 20;
  static const maxReps = 50;
  static const maxHoldSeconds = 120;
  static const maxPaceSeconds = 30;
  static const maxGapSeconds = 60;
  static const maxRestSeconds = 600;
}

/// How a single rep is performed.
sealed class RepStyle {
  const RepStyle();
}

final class HoldStyle extends RepStyle {
  const HoldStyle({required this.seconds, this.autoAdvanceGapSeconds})
    : assert(seconds >= 1 && seconds <= WorkoutLimits.maxHoldSeconds),
      assert(
        autoAdvanceGapSeconds == null ||
            (autoAdvanceGapSeconds >= 1 &&
                autoAdvanceGapSeconds <= WorkoutLimits.maxGapSeconds),
      );

  final int seconds;

  /// Seconds between the end of one rep and the start of the next. Null means
  /// manual: wait for the user's command.
  final int? autoAdvanceGapSeconds;

  bool get isManual => autoAdvanceGapSeconds == null;

  @override
  bool operator ==(Object other) =>
      other is HoldStyle &&
      other.seconds == seconds &&
      other.autoAdvanceGapSeconds == autoAdvanceGapSeconds;

  @override
  int get hashCode => Object.hash(seconds, autoAdvanceGapSeconds);
}

final class TempoStyle extends RepStyle {
  const TempoStyle({required this.paceSeconds})
    : assert(paceSeconds >= 1 && paceSeconds <= WorkoutLimits.maxPaceSeconds);

  /// Seconds from one called rep to the next.
  final int paceSeconds;

  @override
  bool operator ==(Object other) =>
      other is TempoStyle && other.paceSeconds == paceSeconds;

  @override
  int get hashCode => paceSeconds.hashCode;
}

final class WorkoutPlan {
  const WorkoutPlan({
    required this.sets,
    required this.reps,
    required this.restSeconds,
    required this.style,
  }) : assert(sets >= 1 && sets <= WorkoutLimits.maxSets),
       assert(reps >= 1 && reps <= WorkoutLimits.maxReps),
       assert(restSeconds >= 0 && restSeconds <= WorkoutLimits.maxRestSeconds);

  final int sets;
  final int reps;
  final int restSeconds;
  final RepStyle style;

  /// Every cue this plan could emit, so its clips can be loaded up front.
  Set<Cue> get possibleCues => {
    const GetReadyCue(),
    for (var n = 1; n <= 3; n++) CountdownCue(n),
    for (var n = 1; n <= sets; n++) SetStartCue(n),
    ...switch (style) {
      HoldStyle(:final seconds) => {
        for (var n = 1; n <= reps; n++) RepStartCue(n),
        const HoldStartCue(),
        for (var n = 1; n <= seconds; n++) CountCue(n),
        const RelaxCue(),
      },
      TempoStyle() => {for (var n = 1; n <= reps; n++) CountCue(n)},
    },
    if (sets > 1) ...{const RestStartCue(), const EncourageCue()},
    const PausedCue(),
    const ResumedCue(),
    const WorkoutCompleteCue(),
  };

  @override
  bool operator ==(Object other) =>
      other is WorkoutPlan &&
      other.sets == sets &&
      other.reps == reps &&
      other.restSeconds == restSeconds &&
      other.style == style;

  @override
  int get hashCode => Object.hash(sets, reps, restSeconds, style);
}
