import '../../workout/domain/engine/cue.dart';

/// The name a voice pack files each cue under.
///
/// Exhaustive on purpose: a new cue will not compile until it has a line id.
String lineIdFor(Cue cue) => switch (cue) {
  GetReadyCue() => 'get_ready',
  CountdownCue(:final number) => 'countdown_$number',
  SetStartCue(:final number) => 'set_$number',
  RepStartCue(:final number) => 'rep_$number',
  HoldStartCue() => 'hold',
  CountCue(:final number) => 'count_$number',
  RelaxCue() => 'relax',
  RestStartCue() => 'rest',
  EncourageCue() => 'encourage',
  PausedCue() => 'paused',
  ResumedCue() => 'resumed',
  WorkoutCompleteCue() => 'workout_complete',
};
