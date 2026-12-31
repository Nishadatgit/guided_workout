/// A clock that only moves forward. The origin is arbitrary; only differences
/// between readings mean anything.
abstract interface class MonotonicClock {
  Duration get now;
}

/// Backed by the platform's monotonic timer, so wall-clock changes (time zone,
/// network time) cannot disturb a hold.
final class StopwatchClock implements MonotonicClock {
  StopwatchClock() : _stopwatch = Stopwatch()..start();

  final Stopwatch _stopwatch;

  @override
  Duration get now => _stopwatch.elapsed;
}
