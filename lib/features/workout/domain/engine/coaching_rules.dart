/// Which seconds of a hold are counted aloud.
final class HoldCountPolicy {
  const HoldCountPolicy({
    this.countAllUpTo = 60,
    this.thenEvery = 10,
    this.countdownLast = 5,
  }) : assert(countAllUpTo >= 0),
       assert(thenEvery > 0),
       assert(countdownLast >= 0);

  /// Holds up to this long are counted in full. Longer holds count every
  /// second to here, then thin out.
  final int countAllUpTo;
  final int thenEvery;

  /// Closing seconds of a long hold that count down instead of up.
  final int countdownLast;

  bool isLong(int holdSeconds) => holdSeconds > countAllUpTo;

  /// The number to say when [second] seconds of the hold have passed, or null
  /// to stay quiet.
  int? spokenAt(int second, int holdSeconds) {
    if (second < 1 || second > holdSeconds) return null;
    if (!isLong(holdSeconds)) return second;
    final remaining = holdSeconds - second;
    if (remaining == 0) return null;
    if (remaining <= countdownLast) return remaining;
    if (second <= countAllUpTo || second % thenEvery == 0) return second;
    return null;
  }
}

/// Room left for spoken lines. A language with longer phrases supplies larger
/// values instead of needing a different engine.
final class CueTimings {
  const CueTimings({
    this.getReady = const Duration(milliseconds: 1800),
    this.setIntro = const Duration(milliseconds: 1500),
    this.repIntro = const Duration(milliseconds: 1300),
    this.holdTail = const Duration(milliseconds: 800),
    this.relax = const Duration(milliseconds: 1500),
    this.resumeLead = const Duration(milliseconds: 1200),
  });

  final Duration getReady;
  final Duration setIntro;
  final Duration repIntro;

  /// After the last counted second, so the number finishes before "relax".
  final Duration holdTail;
  final Duration relax;

  /// Between "resume" and the clock moving again.
  final Duration resumeLead;
}

/// Pacing a voice pack brings with it.
final class CoachingRules {
  const CoachingRules({
    this.holdCounting = const HoldCountPolicy(),
    this.timings = const CueTimings(),
  });

  final HoldCountPolicy holdCounting;
  final CueTimings timings;
}
