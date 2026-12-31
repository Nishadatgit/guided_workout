/// A language-neutral moment the voice should mark.
///
/// Cues never carry words or file names. A voice pack decides what each one
/// sounds like.
sealed class Cue {
  const Cue();
}

/// A cue whose sound depends on a number.
sealed class NumberedCue extends Cue {
  const NumberedCue(this.number);

  final int number;

  @override
  bool operator ==(Object other) =>
      other is NumberedCue &&
      other.runtimeType == runtimeType &&
      other.number == number;

  @override
  int get hashCode => Object.hash(runtimeType, number);

  @override
  String toString() => '$runtimeType($number)';
}

final class GetReadyCue extends Cue {
  const GetReadyCue();
}

/// Counting down to a start: the last seconds before the first set or the end
/// of a rest.
final class CountdownCue extends NumberedCue {
  const CountdownCue(super.number);
}

final class SetStartCue extends NumberedCue {
  const SetStartCue(super.number);
}

final class RepStartCue extends NumberedCue {
  const RepStartCue(super.number);
}

final class HoldStartCue extends Cue {
  const HoldStartCue();
}

/// A counted second of a hold, or a counted tempo rep.
final class CountCue extends NumberedCue {
  const CountCue(super.number);
}

final class RelaxCue extends Cue {
  const RelaxCue();
}

final class RestStartCue extends Cue {
  const RestStartCue();
}

final class EncourageCue extends Cue {
  const EncourageCue();
}

final class PausedCue extends Cue {
  const PausedCue();
}

final class ResumedCue extends Cue {
  const ResumedCue();
}

final class WorkoutCompleteCue extends Cue {
  const WorkoutCompleteCue();
}

/// A cue and the clock reading at which it was due.
final class TimedCue {
  const TimedCue(this.cue, this.dueAt);

  final Cue cue;
  final Duration dueAt;

  @override
  bool operator ==(Object other) =>
      other is TimedCue && other.cue == cue && other.dueAt == dueAt;

  @override
  int get hashCode => Object.hash(cue, dueAt);

  @override
  String toString() => '$cue @ ${dueAt.inMilliseconds}ms';
}
