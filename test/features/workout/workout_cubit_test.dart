import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/core/time/monotonic_clock.dart';
import 'package:holdfast/features/exercises/domain/exercise.dart';
import 'package:holdfast/features/workout/domain/cue_speaker.dart';
import 'package:holdfast/features/workout/domain/engine/cue.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/domain/engine/workout_snapshot.dart';
import 'package:holdfast/features/workout/domain/workout_command.dart';
import 'package:holdfast/features/workout/domain/workout_host.dart';
import 'package:holdfast/features/workout/presentation/workout_cubit.dart';

import '../../support/workout_fakes.dart';

final class _AsyncClock implements MonotonicClock {
  _AsyncClock(this._async);

  final FakeAsync _async;

  @override
  Duration get now => _async.elapsed;
}

void main() {
  late FakeSpeaker speaker;
  late FakeHost host;
  late FakeHistory history;
  late WorkoutCubit cubit;

  void workout(
    void Function(FakeAsync async) body, {
    int sets = 1,
    int reps = 3,
    int seconds = 5,
  }) => fakeAsync((async) {
    speaker = FakeSpeaker();
    host = FakeHost();
    history = FakeHistory();
    cubit = WorkoutCubit(
      exercise: Exercise(
        name: 'Plank',
        plan: WorkoutPlan(
          sets: sets,
          reps: reps,
          restSeconds: 20,
          style: HoldStyle(seconds: seconds),
        ),
      ),
      speaker: speaker,
      host: host,
      history: history,
      describe: (s) => WorkoutStatus(
        title: 'Plank',
        detail: s.phase.name,
        isPaused: s.isPaused,
        canGoNext: s.canGoNext,
        canSkipRest: s.canSkipRest,
      ),
      clock: _AsyncClock(async),
    );
    unawaited(cubit.start());
    async.flushMicrotasks();
    body(async);
    unawaited(cubit.close());
    async.flushMicrotasks();
    expect(async.nonPeriodicTimerCount, 0, reason: 'no timer left behind');
  });

  WorkoutSnapshot now() => cubit.state.snapshot;

  void elapseTo(FakeAsync async, WorkoutPhase phase) {
    for (var i = 0; i < 2000 && now().phase != phase; i++) {
      async.elapse(const Duration(milliseconds: 100));
    }
    expect(now().phase, phase);
  }

  test('runs on its own timers and speaks the cues', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.waiting);
      expect(speaker.spoken.first, const GetReadyCue());
      expect(speaker.spoken.last, const RelaxCue());
      expect(speaker.spoken.whereType<CountCue>(), hasLength(5));
      expect(host.status!.canGoNext, isTrue);
    });
  });

  test('a double tap moves on once', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.waiting);
      cubit
        ..dispatch(WorkoutCommand.next)
        ..dispatch(WorkoutCommand.next);
      async.elapse(const Duration(milliseconds: 200));
      cubit.dispatch(WorkoutCommand.next);
      expect(now().rep, 2);
      expect(speaker.spoken.whereType<RepStartCue>(), hasLength(2));
    });
  });

  test('a double press on a headset does not go next and then pause', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.waiting);
      host.controller
        ..add(WorkoutCommand.primary)
        ..add(WorkoutCommand.primary);
      expect(now().rep, 2);
      expect(now().isPaused, isFalse);
    });
  });

  test('the headset button follows the moment', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.holding);
      host.controller.add(WorkoutCommand.primary);
      expect(now().isPaused, isTrue);
      async.elapse(const Duration(seconds: 1));
      host.controller.add(WorkoutCommand.primary);
      expect(now().isPaused, isFalse);
    });
  });

  test('stop asks first, and changing your mind carries on', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.holding);
      async.elapse(const Duration(milliseconds: 2300));
      cubit.dispatch(WorkoutCommand.stop);
      expect(cubit.state.isConfirmingStop, isTrue);
      expect(now().isPaused, isTrue);
      host.controller.add(WorkoutCommand.primary);
      expect(now().isPaused, isTrue, reason: 'the question is still open');
      cubit.dispatch(WorkoutCommand.cancelStop);
      expect(cubit.state.isConfirmingStop, isFalse);
      expect(now().isPaused, isFalse);
      expect(now().number, 2);
      expect(history.records, isEmpty);
    });
  });

  test('declining to stop leaves an already paused workout paused', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.holding);
      cubit
        ..dispatch(WorkoutCommand.pause)
        ..dispatch(WorkoutCommand.stop)
        ..dispatch(WorkoutCommand.cancelStop);
      expect(now().isPaused, isTrue);
    });
  });

  test('a confirmed stop saves the reps done and lets go of the phone', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.waiting);
      cubit
        ..dispatch(WorkoutCommand.stop)
        ..dispatch(WorkoutCommand.confirmStop);
      async.flushMicrotasks();
      expect(now().phase, WorkoutPhase.stopped);
      expect(history.records.single.completedReps, 1);
      expect(history.records.single.isComplete, isFalse);
      expect(speaker.events, ['silence', 'release']);
      expect(host.events, ['start', 'stop']);
    });
  });

  test('a stop before the first rep leaves no trace in the history', () {
    workout((async) {
      cubit
        ..dispatch(WorkoutCommand.stop)
        ..dispatch(WorkoutCommand.confirmStop);
      async.flushMicrotasks();
      expect(history.records, isEmpty);
    });
  });

  test('finishing saves the session once', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.complete);
      async.flushMicrotasks();
      expect(speaker.spoken.last, const WorkoutCompleteCue());
      expect(history.records.single.isComplete, isTrue);
      expect(speaker.events, ['release'], reason: 'the last line is not cut');
    }, reps: 1);
  });

  test('a phone call pauses quietly and waits for the user', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.holding);
      final said = speaker.spoken.length;
      speaker.interruptionsController.add(AudioInterruption.otherAudio);
      expect(now().isPaused, isTrue);
      expect(cubit.state.interruption, AudioInterruption.otherAudio);
      async.elapse(const Duration(minutes: 5));
      expect(speaker.spoken, hasLength(said));
      cubit.dispatch(WorkoutCommand.resume);
      expect(cubit.state.interruption, isNull);
      elapseTo(async, WorkoutPhase.waiting);
    });
  });

  test('after the app was held up, only the latest cue is spoken', () {
    workout((async) {
      elapseTo(async, WorkoutPhase.holding);
      final said = speaker.spoken.length;
      async.elapseBlocking(const Duration(seconds: 4));
      async.elapse(const Duration(milliseconds: 1));
      expect(speaker.spoken.length, said + 1);
      expect(speaker.spoken.last, const CountCue(4));
    });
  });

  test('leaving mid-workout releases everything', () {
    workout((async) => elapseTo(async, WorkoutPhase.holding));
    expect(speaker.events, ['silence', 'release']);
    expect(host.events, ['start', 'stop']);
  });

  test('leaving while it is still getting ready starts nothing', () {
    fakeAsync((async) {
      speaker = FakeSpeaker()..preparation = Completer();
      host = FakeHost();
      cubit = WorkoutCubit(
        exercise: const Exercise(
          name: 'Plank',
          plan: WorkoutPlan(
            sets: 1,
            reps: 1,
            restSeconds: 0,
            style: HoldStyle(seconds: 5),
          ),
        ),
        speaker: speaker,
        host: host,
        history: FakeHistory(),
        describe: (_) => const WorkoutStatus(
          title: 'Plank',
          detail: '',
          isPaused: false,
          canGoNext: false,
          canSkipRest: false,
        ),
        clock: _AsyncClock(async),
      );
      unawaited(cubit.start());
      async.flushMicrotasks();
      // As the real speaker does, letting go waits for the preparation.
      speaker.preparation!.complete();
      unawaited(cubit.close());
      async.elapse(const Duration(seconds: 10));
      expect(speaker.spoken, isEmpty);
      expect(host.events, ['start', 'stop']);
      expect(speaker.events.last, 'release');
    });
  });
}
