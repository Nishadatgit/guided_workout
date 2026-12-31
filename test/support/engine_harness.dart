import 'package:holdfast/core/time/monotonic_clock.dart';
import 'package:holdfast/features/workout/domain/engine/coaching_rules.dart';
import 'package:holdfast/features/workout/domain/engine/cue.dart';
import 'package:holdfast/features/workout/domain/engine/workout_engine.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/domain/engine/workout_snapshot.dart';

final class ManualClock implements MonotonicClock {
  @override
  Duration now = Duration.zero;
}

/// Round-number timings, so expected offsets are easy to read.
const testTimings = CueTimings(
  getReady: Duration(seconds: 2),
  setIntro: Duration(seconds: 1),
  repIntro: Duration(seconds: 1),
  holdTail: Duration(milliseconds: 500),
  relax: Duration(seconds: 1),
  resumeLead: Duration(seconds: 1),
);

/// Runs an engine the way the app does: sleep to the deadline, advance.
final class EngineHarness {
  EngineHarness(
    WorkoutPlan plan, {
    CoachingRules rules = const CoachingRules(timings: testTimings),
  }) {
    engine = WorkoutEngine(plan: plan, clock: clock, rules: rules);
  }

  final clock = ManualClock();
  late final WorkoutEngine engine;
  final log = <TimedCue>[];

  WorkoutSnapshot get snapshot => engine.snapshot;
  List<Cue> get cues => [for (final entry in log) entry.cue];

  void run(List<TimedCue> Function() command) => log.addAll(command());

  /// Advances through every deadline within [span], waking [lateBy] after each.
  void elapse(Duration span, {Duration lateBy = Duration.zero}) {
    final end = clock.now + span;
    while (true) {
      final deadline = engine.nextDeadline;
      if (deadline == null || deadline > end) break;
      final wake = deadline + lateBy;
      if (wake > clock.now) clock.now = wake;
      log.addAll(engine.advance());
    }
    if (clock.now < end) clock.now = end;
    log.addAll(engine.advance());
  }

  void elapseSeconds(num seconds) =>
      elapse(Duration(milliseconds: (seconds * 1000).round()));

  /// Runs until [phase] begins, failing if it does not within an hour.
  void runTo(WorkoutPhase phase, {int? rep, int? set}) {
    final limit = clock.now + const Duration(hours: 1);
    bool reached() =>
        snapshot.phase == phase &&
        (rep == null || snapshot.rep == rep) &&
        (set == null || snapshot.set == set);
    while (!reached()) {
      final deadline = engine.nextDeadline;
      if (deadline == null || deadline > limit) {
        throw StateError('Stuck in ${snapshot.phase} before reaching $phase');
      }
      clock.now = deadline;
      log.addAll(engine.advance());
    }
  }

  Duration dueAt(Cue cue) => log.firstWhere((e) => e.cue == cue).dueAt;
}
