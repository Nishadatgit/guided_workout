import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/time/monotonic_clock.dart';
import '../../exercises/domain/exercise.dart';
import '../../history/domain/history_repository.dart';
import '../../history/domain/session_record.dart';
import '../domain/cue_speaker.dart';
import '../domain/engine/cue.dart';
import '../domain/engine/workout_engine.dart';
import '../domain/engine/workout_snapshot.dart';
import '../domain/workout_command.dart';
import '../domain/workout_host.dart';

final class WorkoutState {
  const WorkoutState({
    required this.snapshot,
    this.isConfirmingStop = false,
    this.interruption,
  });

  final WorkoutSnapshot snapshot;

  /// The workout is paused behind a "stop?" question.
  final bool isConfirmingStop;

  /// Why the workout paused itself, until it runs again.
  final AudioInterruption? interruption;
}

/// Runs one workout: wakes the engine on time, voices its cues, and takes
/// commands from every source through [dispatch].
final class WorkoutCubit extends Cubit<WorkoutState>
    implements WorkoutCommandSink {
  /// [describe] words the lock-screen status in the user's language.
  factory WorkoutCubit({
    required Exercise exercise,
    required CueSpeaker speaker,
    required WorkoutHost host,
    required HistoryRepository history,
    required WorkoutStatus Function(WorkoutSnapshot) describe,
    MonotonicClock? clock,
  }) {
    final steady = clock ?? StopwatchClock();
    final engine = WorkoutEngine(plan: exercise.plan, clock: steady);
    return WorkoutCubit._(
      exercise,
      speaker,
      host,
      history,
      describe,
      steady,
      engine,
    );
  }

  WorkoutCubit._(
    this.exercise,
    this._speaker,
    this._host,
    this._history,
    this._describe,
    this._clock,
    this._engine,
  ) : super(WorkoutState(snapshot: _engine.snapshot));

  /// Two presses of the same button closer than this are one press.
  static const _doublePressWindow = Duration(milliseconds: 700);

  final Exercise exercise;
  final CueSpeaker _speaker;
  final WorkoutHost _host;
  final HistoryRepository _history;
  final WorkoutStatus Function(WorkoutSnapshot) _describe;
  final MonotonicClock _clock;

  WorkoutEngine _engine;
  Timer? _timer;
  final _subscriptions = <StreamSubscription<Object?>>[];

  WorkoutCommand? _lastPress;
  Duration _lastPressAt = Duration.zero;

  bool _isConfirmingStop = false;
  bool _resumeIfNotStopped = false;
  AudioInterruption? _interruption;
  bool _isWrappedUp = false;

  /// The workout at this very moment, for drawing between two states. Only the
  /// engine knows that its clock stands still for a beat after a resume, so a
  /// screen that extrapolated from [state] would run ahead and jump back.
  WorkoutSnapshot get liveSnapshot => _engine.snapshot;

  Future<void> start() async {
    // The background service has to start while the app is on screen, and
    // Android wants it running before any audio is.
    await _host.start(_describe(_engine.snapshot));
    // Not isClosed: that only turns true once close() has let go of the audio,
    // and leaving during the preparation must not start a workout meanwhile.
    if (_isWrappedUp) return _host.stop();
    final rules = await _speaker.prepare(exercise.plan.possibleCues);
    if (_isWrappedUp) return _speaker.release();
    _engine = WorkoutEngine(plan: exercise.plan, clock: _clock, rules: rules);
    _subscriptions
      ..add(_host.commands.listen(dispatch))
      ..add(_speaker.interruptions.listen(_onInterruption));
    _apply(_engine.start());
  }

  @override
  void dispatch(WorkoutCommand command) {
    final snapshot = _engine.snapshot;
    if (_isWrappedUp || snapshot.phase == WorkoutPhase.idle) return;
    final now = _clock.now;
    if (command == _lastPress && now - _lastPressAt < _doublePressWindow) {
      return;
    }
    _lastPress = command;
    _lastPressAt = now;

    // While the question is open, only an answer to it counts. Otherwise a
    // headset press could restart the workout behind the dialog.
    if (_isConfirmingStop &&
        command != WorkoutCommand.confirmStop &&
        command != WorkoutCommand.cancelStop) {
      return;
    }
    _perform(command);
  }

  void _perform(WorkoutCommand command) {
    switch (command) {
      case WorkoutCommand.next:
        _apply(_engine.next());
      case WorkoutCommand.pause:
        _apply(_engine.pause());
      case WorkoutCommand.resume:
        _apply(_engine.resume());
      case WorkoutCommand.repeatRep:
        _apply(_engine.repeatRep());
      case WorkoutCommand.skipRest:
        _apply(_engine.skipRest());
      case WorkoutCommand.primary:
        final resolved = resolvePrimary(_engine.snapshot);
        if (resolved != null) _perform(resolved);
      case WorkoutCommand.stop:
        _isConfirmingStop = true;
        _resumeIfNotStopped = !_engine.snapshot.isPaused;
        _apply(_engine.pause());
      case WorkoutCommand.confirmStop:
        if (!_isConfirmingStop) return;
        _isConfirmingStop = false;
        _engine.stop();
        _speaker.silence();
        _apply(const []);
      case WorkoutCommand.cancelStop:
        if (!_isConfirmingStop) return;
        _isConfirmingStop = false;
        _apply(_resumeIfNotStopped ? _engine.resume() : const []);
    }
  }

  void _onInterruption(AudioInterruption interruption) {
    if (_engine.snapshot.isFinished) return;
    // Whatever cut in still has the user's attention, so carrying on is left to
    // them, even from behind the stop question.
    _resumeIfNotStopped = false;
    if (_engine.snapshot.isPaused) return;
    _interruption = interruption;
    // Nothing is spoken: the call, or the room, should not hear the coach.
    _engine.pause();
    _speaker.silence();
    _apply(const []);
  }

  void _apply(List<TimedCue> cues) {
    if (isClosed) return;
    // Several cues at once means the app was held up. Only the latest still
    // matches where the workout is.
    if (cues.isNotEmpty) _speaker.speak(cues.last.cue);

    final snapshot = _engine.snapshot;
    if (!snapshot.isPaused) _interruption = null;
    emit(
      WorkoutState(
        snapshot: snapshot,
        isConfirmingStop: _isConfirmingStop,
        interruption: _interruption,
      ),
    );
    _timer?.cancel();
    if (snapshot.isFinished) {
      unawaited(_wrapUp(snapshot));
      return;
    }
    _host.update(_describe(snapshot));
    if (_engine.nextDeadline case final deadline?) {
      final wait = deadline - _clock.now;
      _timer = Timer(
        wait.isNegative ? Duration.zero : wait,
        () => _apply(_engine.advance()),
      );
    }
  }

  Future<void> _wrapUp(WorkoutSnapshot snapshot) async {
    if (_isWrappedUp) return;
    _isWrappedUp = true;
    try {
      if (snapshot.completedReps > 0) {
        await _history.add(
          SessionRecord(
            exerciseName: exercise.name,
            finishedAt: DateTime.now(),
            sets: exercise.plan.sets,
            repsPerSet: exercise.plan.reps,
            completedReps: snapshot.completedReps,
          ),
        );
      }
    } finally {
      // A full disk must not leave the audio and the background service open.
      await _release();
    }
  }

  Future<void> _release() async {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    // The last line has to finish before the background service may go.
    await _speaker.release();
    await _host.stop();
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    if (!_isWrappedUp) {
      _isWrappedUp = true;
      _speaker.silence();
      await _release();
    }
    return super.close();
  }
}
