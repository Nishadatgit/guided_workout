import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/workout/domain/engine/cue.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/domain/engine/workout_snapshot.dart';

import '../../support/engine_harness.dart';

WorkoutPlan hold({
  int sets = 1,
  int reps = 1,
  int seconds = 3,
  int rest = 5,
  int? gap,
}) => WorkoutPlan(
  sets: sets,
  reps: reps,
  restSeconds: rest,
  style: HoldStyle(seconds: seconds, autoAdvanceGapSeconds: gap),
);

WorkoutPlan tempo({int sets = 1, int reps = 3, int pace = 3, int rest = 5}) =>
    WorkoutPlan(
      sets: sets,
      reps: reps,
      restSeconds: rest,
      style: TempoStyle(paceSeconds: pace),
    );

EngineHarness started(WorkoutPlan plan) {
  final harness = EngineHarness(plan);
  harness.run(harness.engine.start);
  return harness;
}

void main() {
  group('hold, manual', () {
    test('speaks the whole script in order', () {
      final h = started(hold(sets: 2, reps: 2, seconds: 3, rest: 5));
      for (var set = 1; set <= 2; set++) {
        h.runTo(WorkoutPhase.waiting, set: set);
        h.run(h.engine.next);
        if (set == 1) h.runTo(WorkoutPhase.setIntro, set: 2);
      }
      h.runTo(WorkoutPhase.complete);

      List<Cue> rep(int n) => [
        RepStartCue(n),
        const HoldStartCue(),
        const CountCue(1),
        const CountCue(2),
        const CountCue(3),
        const RelaxCue(),
      ];
      expect(h.cues, [
        const GetReadyCue(),
        const CountdownCue(3),
        const CountdownCue(2),
        const CountdownCue(1),
        const SetStartCue(1),
        ...rep(1),
        ...rep(2),
        const RestStartCue(),
        const CountdownCue(3),
        const CountdownCue(2),
        const CountdownCue(1),
        const SetStartCue(2),
        ...rep(1),
        ...rep(2),
        const WorkoutCompleteCue(),
      ]);
    });

    test('counts land on whole seconds from the start of the hold', () {
      final h = started(hold(seconds: 10))..runTo(WorkoutPhase.complete);
      final start = h.dueAt(const HoldStartCue());
      for (var n = 1; n <= 10; n++) {
        expect(h.dueAt(CountCue(n)) - start, Duration(seconds: n));
      }
    });

    test('waits indefinitely between reps', () {
      final h = started(hold(reps: 2))..runTo(WorkoutPhase.waiting);
      expect(h.engine.nextDeadline, isNull);
      final spoken = h.log.length;
      h.elapse(const Duration(hours: 1));
      expect(h.log, hasLength(spoken));
      h.run(h.engine.next);
      expect(h.cues.last, const RepStartCue(2));
    });

    test('next is accepted during relax, and ignored elsewhere', () {
      final h = started(hold(sets: 2, reps: 2));
      for (final phase in [
        WorkoutPhase.ready,
        WorkoutPhase.countdown,
        WorkoutPhase.setIntro,
        WorkoutPhase.repIntro,
        WorkoutPhase.holding,
      ]) {
        h.runTo(phase);
        h.run(h.engine.next);
        expect(h.snapshot.phase, phase);
      }
      h.runTo(WorkoutPhase.relaxing);
      h.run(h.engine.next);
      expect(h.snapshot.phase, WorkoutPhase.repIntro);
      expect(h.snapshot.rep, 2);

      h.runTo(WorkoutPhase.relaxing);
      h.run(h.engine.next);
      expect(h.snapshot.phase, WorkoutPhase.relaxing, reason: 'last rep');
      h.runTo(WorkoutPhase.resting);
      h.run(h.engine.next);
      expect(h.snapshot.phase, WorkoutPhase.resting);
    });
  });

  group('hold, auto', () {
    test('starts the next rep once the gap after the hold has passed', () {
      final h = started(hold(reps: 2, gap: 4))..runTo(WorkoutPhase.complete);
      expect(
        h.dueAt(const RepStartCue(2)) - h.dueAt(const RelaxCue()),
        const Duration(seconds: 4),
      );
    });

    test('a gap shorter than the relax line still holds', () {
      final h = EngineHarness(hold(reps: 2, gap: 1));
      h.run(h.engine.start);
      h.runTo(WorkoutPhase.complete);
      expect(
        h.dueAt(const RepStartCue(2)) - h.dueAt(const RelaxCue()),
        const Duration(seconds: 1),
      );
    });

    test('next cuts the gap short', () {
      final h = started(hold(reps: 2, gap: 30))..runTo(WorkoutPhase.gap);
      h.run(h.engine.next);
      expect(h.snapshot.phase, WorkoutPhase.repIntro);
      expect(h.snapshot.rep, 2);
    });
  });

  group('tempo', () {
    test('calls reps at the pace, then gives the last rep its time', () {
      final h = started(tempo(sets: 2, reps: 3, pace: 3))
        ..runTo(WorkoutPhase.resting);
      final first = h.dueAt(const CountCue(1));
      expect(h.dueAt(const CountCue(2)) - first, const Duration(seconds: 3));
      expect(h.dueAt(const CountCue(3)) - first, const Duration(seconds: 6));
      expect(h.dueAt(const RestStartCue()) - first, const Duration(seconds: 9));
      expect(h.cues, isNot(contains(const HoldStartCue())));
      expect(h.cues, isNot(contains(const RepStartCue(1))));
      h.runTo(WorkoutPhase.complete);
      expect(h.snapshot.completedReps, 6);
    });

    test('repeat calls the same number again, then carries on', () {
      final h = started(tempo())..runTo(WorkoutPhase.tempoRep, rep: 2);
      h.elapseSeconds(1);
      h.run(h.engine.repeatRep);
      h.runTo(WorkoutPhase.complete);
      expect(h.cues.whereType<CountCue>().map((c) => c.number), [1, 2, 2, 3]);
      expect(h.snapshot.completedReps, 3);
    });
  });

  group('pause and resume', () {
    test('mid-hold keeps the exact position', () {
      final h = started(hold(seconds: 5))..runTo(WorkoutPhase.holding);
      final holdStart = h.clock.now;
      h.elapseSeconds(2.4);
      h.run(h.engine.pause);
      expect(h.snapshot.number, 2);
      expect(h.engine.nextDeadline, isNull);

      h.elapse(const Duration(minutes: 3));
      expect(h.snapshot.number, 2);
      expect(h.snapshot.elapsed, const Duration(milliseconds: 2400));

      final resumedAt = h.clock.now;
      h.run(h.engine.resume);
      h.runTo(WorkoutPhase.complete);
      // One second of lead, then the 600 ms that were left of this second.
      expect(
        h.dueAt(const CountCue(3)) - resumedAt,
        const Duration(milliseconds: 1600),
      );
      expect(h.cues.whereType<CountCue>().map((c) => c.number), [
        1,
        2,
        3,
        4,
        5,
      ]);
      expect(
        h.dueAt(const CountCue(2)) - holdStart,
        const Duration(seconds: 2),
      );
    });

    test('pausing again during the resume lead loses nothing', () {
      final h = started(hold(seconds: 5))..runTo(WorkoutPhase.holding);
      h.elapseSeconds(2.4);
      h.run(h.engine.pause);
      h.run(h.engine.resume);
      h.elapseSeconds(0.3);
      h.run(h.engine.pause);
      expect(h.snapshot.elapsed, const Duration(milliseconds: 2400));
    });

    test('next is ignored while paused', () {
      final h = started(hold(reps: 2))..runTo(WorkoutPhase.waiting);
      h.run(h.engine.pause);
      h.run(h.engine.next);
      expect(h.snapshot.isPaused, isTrue);
      h.run(h.engine.resume);
      h.run(h.engine.next);
      expect(h.snapshot.rep, 2);
    });

    test('a pause during rest freezes the seconds left', () {
      final h = started(tempo(sets: 2, rest: 30))..runTo(WorkoutPhase.resting);
      h.elapseSeconds(10);
      h.run(h.engine.pause);
      h.elapseSeconds(100);
      expect(h.snapshot.number, 20);
    });

    test('pausing twice, or resuming while running, does nothing', () {
      final h = started(hold())..runTo(WorkoutPhase.holding);
      expect(h.engine.resume(), isEmpty);
      h.run(h.engine.pause);
      expect(h.engine.pause(), isEmpty);
    });
  });

  group('repeat', () {
    test('mid-hold restarts the rep from its announcement', () {
      final h = started(hold(reps: 2, seconds: 5))..runTo(WorkoutPhase.holding);
      h.elapseSeconds(3);
      h.run(h.engine.repeatRep);
      expect(h.cues.last, const RepStartCue(1));
      h.runTo(WorkoutPhase.waiting);
      expect(h.cues.sublist(h.cues.length - 7), const [
        HoldStartCue(),
        CountCue(1),
        CountCue(2),
        CountCue(3),
        CountCue(4),
        CountCue(5),
        RelaxCue(),
      ]);
      expect(h.snapshot.completedReps, 1);
    });

    test('while waiting repeats the finished rep without double counting', () {
      final h = started(hold(reps: 2))..runTo(WorkoutPhase.waiting);
      h.run(h.engine.repeatRep);
      expect(h.snapshot.rep, 1);
      expect(h.snapshot.completedReps, 1);
      h.runTo(WorkoutPhase.waiting);
      expect(h.snapshot.completedReps, 1);
    });

    test('during rest goes back to the last rep, then rests again', () {
      final h = started(hold(sets: 2, rest: 30))..runTo(WorkoutPhase.resting);
      h.elapseSeconds(5);
      h.run(h.engine.repeatRep);
      expect(h.snapshot.phase, WorkoutPhase.repIntro);
      expect(h.snapshot.set, 1);
      h.runTo(WorkoutPhase.resting);
      expect(h.snapshot.number, 30);
    });

    test('while paused resumes into the repeated rep', () {
      final h = started(hold(seconds: 5))..runTo(WorkoutPhase.holding);
      h.run(h.engine.pause);
      h.run(h.engine.repeatRep);
      expect(h.snapshot.isPaused, isFalse);
      expect(h.snapshot.phase, WorkoutPhase.repIntro);
    });

    test('is ignored before the first rep and after the end', () {
      final h = started(hold());
      h.run(h.engine.repeatRep);
      expect(h.snapshot.phase, WorkoutPhase.ready);
      h.runTo(WorkoutPhase.complete);
      h.run(h.engine.repeatRep);
      expect(h.snapshot.phase, WorkoutPhase.complete);
    });
  });

  group('rest', () {
    test('counts down the last three seconds', () {
      final h = started(hold(sets: 2, rest: 30))
        ..runTo(WorkoutPhase.setIntro, set: 2);
      final rest = h.dueAt(const RestStartCue());
      final countdown = h.log
          .where((e) => e.cue is CountdownCue && e.dueAt > rest)
          .map((e) => (e.cue as CountdownCue, (e.dueAt - rest).inSeconds));
      expect(countdown, const [
        (CountdownCue(3), 27),
        (CountdownCue(2), 28),
        (CountdownCue(1), 29),
      ]);
      expect(h.dueAt(const SetStartCue(2)) - rest, const Duration(seconds: 30));
    });

    test('encourages only when there is time to', () {
      final long = started(hold(sets: 2, rest: 10))
        ..runTo(WorkoutPhase.complete);
      final short = started(hold(sets: 2, rest: 9))
        ..runTo(WorkoutPhase.complete);
      expect(long.cues, contains(const EncourageCue()));
      expect(short.cues, isNot(contains(const EncourageCue())));
    });

    test('skip goes straight to the next set', () {
      final h = started(hold(sets: 2, rest: 300))..runTo(WorkoutPhase.resting);
      h.elapseSeconds(4);
      h.run(h.engine.skipRest);
      expect(h.cues.last, const SetStartCue(2));
      expect(h.snapshot.set, 2);
      expect(h.snapshot.rep, 1);
    });

    test('skip is ignored outside a rest', () {
      final h = started(hold(sets: 2))..runTo(WorkoutPhase.holding);
      h.run(h.engine.skipRest);
      expect(h.snapshot.phase, WorkoutPhase.holding);
      expect(h.snapshot.set, 1);
    });

    test('zero rest runs sets back to back', () {
      final h = started(hold(sets: 2, rest: 0))..runTo(WorkoutPhase.complete);
      expect(h.cues, isNot(contains(const RestStartCue())));
      expect(h.cues, contains(const SetStartCue(2)));
    });
  });

  group('finishing', () {
    test('the last rep of the last set ends the workout with no rest', () {
      final h = started(hold(sets: 2, reps: 1))..runTo(WorkoutPhase.complete);
      expect(h.cues.whereType<RestStartCue>(), hasLength(1));
      expect(h.cues.last, const WorkoutCompleteCue());
      expect(h.snapshot.completedSets, 2);
      expect(h.snapshot.completedReps, 2);
      expect(h.engine.nextDeadline, isNull);
    });

    test('stopping keeps the reps done so far and goes quiet', () {
      final h = started(hold(sets: 2, reps: 3))..runTo(WorkoutPhase.waiting);
      h.run(h.engine.next);
      h.runTo(WorkoutPhase.holding);
      h.engine.stop();
      expect(h.snapshot.phase, WorkoutPhase.stopped);
      expect(h.snapshot.completedReps, 1);
      expect(h.snapshot.completedSets, 0);
      final spoken = h.log.length;
      h.elapse(const Duration(minutes: 1));
      expect(h.log, hasLength(spoken));
    });
  });

  group('long holds', () {
    List<int> counted(int seconds) =>
        (started(hold(seconds: seconds))..runTo(WorkoutPhase.complete)).cues
            .whereType<CountCue>()
            .map((c) => c.number)
            .toList();
    List<int> upTo(int n) => [for (var i = 1; i <= n; i++) i];

    test('sixty seconds is counted in full', () {
      expect(counted(60), upTo(60));
    });

    test('past sixty thins to tens, then counts down the last five', () {
      expect(counted(90), [...upTo(60), 70, 80, 5, 4, 3, 2, 1]);
      expect(counted(120), [...upTo(60), 70, 80, 90, 100, 110, 5, 4, 3, 2, 1]);
    });

    test('the countdown wins where it overlaps the full count', () {
      expect(counted(62), [...upTo(56), 5, 4, 3, 2, 1]);
    });

    test('the countdown ends exactly when the hold does', () {
      final h = started(hold(seconds: 90))..runTo(WorkoutPhase.holding);
      final start = h.clock.now;
      h.runTo(WorkoutPhase.relaxing);
      expect(h.dueAt(const RelaxCue()) - start, const Duration(seconds: 90));
    });

    test('the display follows the voice into the countdown', () {
      final h = started(hold(seconds: 90))..runTo(WorkoutPhase.holding);
      h.elapseSeconds(84);
      expect(h.snapshot.number, 84);
      h.elapseSeconds(1);
      expect(h.snapshot.number, 5);
    });
  });

  group('timing', () {
    test('waking late every time adds no drift', () {
      final punctual = started(hold(sets: 3, seconds: 45))
        ..elapse(const Duration(minutes: 5));
      final tardy = started(hold(sets: 3, seconds: 45))
        ..elapse(
          const Duration(minutes: 5),
          lateBy: const Duration(milliseconds: 90),
        );
      expect(tardy.log, punctual.log);
    });

    test('one very late wake-up lands in the right place', () {
      final h = started(tempo(reps: 10, pace: 3))
        ..runTo(WorkoutPhase.tempoRep, rep: 1);
      h.clock.now += const Duration(seconds: 13);
      h.run(h.engine.advance);
      expect(h.snapshot.rep, 5);
      expect(h.snapshot.completedReps, 4);
    });
  });

  test('a plan lists every cue it can emit', () {
    for (final plan in [
      hold(sets: 3, reps: 2, seconds: 120, rest: 20, gap: 2),
      tempo(sets: 2, reps: 50, pace: 1, rest: 15),
    ]) {
      final h = started(plan)..runTo(WorkoutPhase.complete);
      expect(plan.possibleCues, containsAll(h.cues.toSet()));
    }
  });
}
