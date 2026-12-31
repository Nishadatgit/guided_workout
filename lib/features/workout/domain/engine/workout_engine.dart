import '../../../../core/time/monotonic_clock.dart';
import 'coaching_rules.dart';
import 'cue.dart';
import 'workout_plan.dart';
import 'workout_snapshot.dart';

/// The workout as an explicit state machine.
///
/// Each phase is a timeline of offsets from its own start, and the next phase
/// starts at the exact boundary of the last one rather than whenever the caller
/// happened to notice. Late calls to [advance] therefore never add up to drift.
///
/// The engine owns no timer. The caller waits until [nextDeadline], calls
/// [advance], and voices the cues it returns.
final class WorkoutEngine {
  WorkoutEngine({
    required this.plan,
    required this._clock,
    this.rules = const CoachingRules(),
  });

  static const _second = Duration(seconds: 1);
  static const _encourageAfter = Duration(milliseconds: 2500);
  static const _shortestRestToEncourage = 10;

  final WorkoutPlan plan;
  final CoachingRules rules;
  final MonotonicClock _clock;

  WorkoutPhase _phase = WorkoutPhase.idle;
  int _set = 1;
  int _rep = 1;
  int _completedReps = 0;

  /// Clock reading at which the current phase was at position zero.
  Duration _origin = Duration.zero;
  Duration? _duration;
  List<_Mark> _marks = const [];
  int _nextMark = 0;

  /// Position frozen by a pause; null while running.
  Duration? _pausedAt;

  /// After a resume the clock runs up to the old position through a short lead.
  /// The position never reads lower than this meanwhile.
  Duration _positionFloor = Duration.zero;

  bool get _isPaused => _pausedAt != null;
  bool get _isLastRep => _rep == plan.reps;
  bool get _isLastSet => _set == plan.sets;

  bool get _canGoNext =>
      !_isPaused &&
      switch (_phase) {
        WorkoutPhase.waiting || WorkoutPhase.gap => true,
        WorkoutPhase.relaxing => !_isLastRep,
        _ => false,
      };

  bool get _canRepeat => switch (_phase) {
    WorkoutPhase.repIntro ||
    WorkoutPhase.holding ||
    WorkoutPhase.relaxing ||
    WorkoutPhase.waiting ||
    WorkoutPhase.gap ||
    WorkoutPhase.tempoRep ||
    WorkoutPhase.resting => true,
    _ => false,
  };

  /// Clock reading at which something next happens, or null when nothing will
  /// until a command arrives.
  Duration? get nextDeadline {
    if (_isPaused || _phase == WorkoutPhase.idle) return null;
    if (_nextMark < _marks.length) return _origin + _marks[_nextMark].offset;
    final duration = _duration;
    return duration == null ? null : _origin + duration;
  }

  WorkoutSnapshot get snapshot {
    final position = _position;
    return WorkoutSnapshot(
      phase: _phase,
      isPaused: _isPaused,
      set: _set,
      sets: plan.sets,
      rep: _rep,
      reps: plan.reps,
      number: _numberAt(position),
      elapsed: position,
      duration: _duration,
      completedReps: _completedReps,
      canGoNext: _canGoNext,
      canRepeat: _canRepeat,
    );
  }

  List<TimedCue> start() {
    if (_phase != WorkoutPhase.idle) return const [];
    _enter(WorkoutPhase.ready, _clock.now);
    return advance();
  }

  /// Catches up with the clock and returns the cues that fell due, in order.
  List<TimedCue> advance() {
    if (_isPaused || _phase == WorkoutPhase.idle) return const [];
    final now = _clock.now;
    final due = <TimedCue>[];
    while (true) {
      final position = now - _origin;
      while (_nextMark < _marks.length &&
          _marks[_nextMark].offset <= position) {
        final mark = _marks[_nextMark++];
        final cue = mark.cue;
        if (cue != null) due.add(TimedCue(cue, _origin + mark.offset));
      }
      final duration = _duration;
      if (duration == null || position < duration) return due;
      _finishPhase(_origin + duration);
    }
  }

  /// Moves on to the next rep. Ignored unless one is waiting to start.
  List<TimedCue> next() => _command((now) {
    if (_canGoNext) _enterNextRep(now);
  });

  List<TimedCue> pause() {
    final due = advance();
    if (_isPaused || _phase == WorkoutPhase.idle || _phase.isFinished) {
      return due;
    }
    _pausedAt = _position;
    return [...due, TimedCue(const PausedCue(), _clock.now)];
  }

  List<TimedCue> resume() {
    final position = _pausedAt;
    if (position == null) return const [];
    final now = _clock.now;
    _pausedAt = null;
    _positionFloor = position;
    _origin = now + rules.timings.resumeLead - position;
    return [TimedCue(const ResumedCue(), now), ...advance()];
  }

  /// Does the current rep again. During a rest, that is the rep just finished.
  List<TimedCue> repeatRep() => _command((now) {
    if (!_canRepeat) return;
    _pausedAt = null;
    _enterRep(now);
  });

  List<TimedCue> skipRest() => _command((now) {
    if (_phase != WorkoutPhase.resting) return;
    _pausedAt = null;
    _enterNextSet(now);
  });

  void stop() {
    advance();
    if (_phase.isFinished) return;
    _pausedAt = null;
    _enter(WorkoutPhase.stopped, _clock.now);
  }

  List<TimedCue> _command(void Function(Duration now) apply) {
    final due = advance();
    apply(_clock.now);
    return [...due, ...advance()];
  }

  Duration get _position {
    final paused = _pausedAt;
    if (paused != null) return paused;
    if (_phase == WorkoutPhase.idle) return Duration.zero;
    final position = _clock.now - _origin;
    return position < _positionFloor ? _positionFloor : position;
  }

  void _finishPhase(Duration at) {
    switch (_phase) {
      case WorkoutPhase.ready:
        _enter(WorkoutPhase.countdown, at);
      case WorkoutPhase.countdown:
        _enter(WorkoutPhase.setIntro, at);
      case WorkoutPhase.setIntro:
        _enterRep(at);
      case WorkoutPhase.repIntro:
        _enter(WorkoutPhase.holding, at);
      case WorkoutPhase.holding:
        _markRepComplete();
        _enter(WorkoutPhase.relaxing, at);
      case WorkoutPhase.relaxing:
        if (_isLastRep) {
          _finishSet(at);
        } else if (_gapAfterRelax case final gap?) {
          gap > Duration.zero
              ? _enter(WorkoutPhase.gap, at)
              : _enterNextRep(at);
        } else {
          _enter(WorkoutPhase.waiting, at);
        }
      case WorkoutPhase.gap:
        _enterNextRep(at);
      case WorkoutPhase.tempoRep:
        _markRepComplete();
        _isLastRep ? _finishSet(at) : _enterNextRep(at);
      case WorkoutPhase.resting:
        _enterNextSet(at);
      case WorkoutPhase.idle:
      case WorkoutPhase.waiting:
      case WorkoutPhase.complete:
      case WorkoutPhase.stopped:
        throw StateError('$_phase ends only on a command');
    }
  }

  void _markRepComplete() {
    final done = (_set - 1) * plan.reps + _rep;
    // Repeating a finished rep must not count it twice or take it away.
    if (done > _completedReps) _completedReps = done;
  }

  void _finishSet(Duration at) {
    if (_isLastSet) {
      _enter(WorkoutPhase.complete, at);
    } else if (plan.restSeconds == 0) {
      _enterNextSet(at);
    } else {
      _enter(WorkoutPhase.resting, at);
    }
  }

  void _enterNextSet(Duration at) {
    _set++;
    _rep = 1;
    _enter(WorkoutPhase.setIntro, at);
  }

  void _enterNextRep(Duration at) {
    _rep++;
    _enterRep(at);
  }

  void _enterRep(Duration at) => _enter(switch (plan.style) {
    HoldStyle() => WorkoutPhase.repIntro,
    TempoStyle() => WorkoutPhase.tempoRep,
  }, at);

  void _enter(WorkoutPhase phase, Duration at) {
    _phase = phase;
    _origin = at;
    _positionFloor = Duration.zero;
    _nextMark = 0;
    _duration = _durationOf(phase);
    _marks = _marksOf(phase);
  }

  Duration? _durationOf(WorkoutPhase phase) {
    final timings = rules.timings;
    return switch (phase) {
      WorkoutPhase.ready => timings.getReady,
      WorkoutPhase.countdown => _second * 3,
      WorkoutPhase.setIntro => timings.setIntro,
      WorkoutPhase.repIntro => timings.repIntro,
      WorkoutPhase.holding =>
        _second * _holdSeconds +
            (rules.holdCounting.isLong(_holdSeconds)
                ? Duration.zero
                : timings.holdTail),
      WorkoutPhase.relaxing => _relaxDuration,
      WorkoutPhase.gap => _gapAfterRelax,
      WorkoutPhase.tempoRep => _second * _paceSeconds,
      WorkoutPhase.resting => _second * plan.restSeconds,
      WorkoutPhase.idle ||
      WorkoutPhase.waiting ||
      WorkoutPhase.complete ||
      WorkoutPhase.stopped => null,
    };
  }

  List<_Mark> _marksOf(WorkoutPhase phase) => switch (phase) {
    WorkoutPhase.ready => const [_Mark(Duration.zero, GetReadyCue())],
    WorkoutPhase.countdown => [
      for (var i = 0; i < 3; i++) _Mark(_second * i, CountdownCue(3 - i)),
    ],
    WorkoutPhase.setIntro => [_Mark(Duration.zero, SetStartCue(_set))],
    WorkoutPhase.repIntro => [_Mark(Duration.zero, RepStartCue(_rep))],
    WorkoutPhase.holding => [
      const _Mark(Duration.zero, HoldStartCue()),
      for (var s = 1; s <= _holdSeconds; s++)
        _Mark(_second * s, switch (rules.holdCounting.spokenAt(
          s,
          _holdSeconds,
        )) {
          final n? => CountCue(n),
          null => null,
        }),
    ],
    WorkoutPhase.relaxing => const [_Mark(Duration.zero, RelaxCue())],
    WorkoutPhase.gap => _everySecondOf(_gapAfterRelax!),
    WorkoutPhase.tempoRep => [_Mark(Duration.zero, CountCue(_rep))],
    WorkoutPhase.resting => _restMarks(),
    WorkoutPhase.complete => const [_Mark(Duration.zero, WorkoutCompleteCue())],
    WorkoutPhase.idle ||
    WorkoutPhase.waiting ||
    WorkoutPhase.stopped => const [],
  };

  List<_Mark> _restMarks() {
    final rest = plan.restSeconds;
    return [
      const _Mark(Duration.zero, RestStartCue()),
      for (var s = 1; s < rest; s++) ...[
        _Mark(_second * s, rest - s <= 3 ? CountdownCue(rest - s) : null),
        if (s == _encourageAfter.inSeconds && rest >= _shortestRestToEncourage)
          const _Mark(_encourageAfter, EncourageCue()),
      ],
    ];
  }

  /// Silent marks that only move the displayed number. Aligned to the end, so
  /// the last one always shows a whole second.
  static List<_Mark> _everySecondOf(Duration length) => [
    for (
      var left = _second * (length.inMicroseconds ~/ _second.inMicroseconds);
      left > Duration.zero;
      left -= _second
    )
      _Mark(length - left, null),
  ];

  int? _numberAt(Duration position) {
    switch (_phase) {
      case WorkoutPhase.countdown:
        return 3 - position.inSeconds.clamp(0, 2);
      case WorkoutPhase.holding:
        final held = position.inSeconds.clamp(0, _holdSeconds);
        final left = _holdSeconds - held;
        final countingDown =
            rules.holdCounting.isLong(_holdSeconds) &&
            left > 0 &&
            left <= rules.holdCounting.countdownLast;
        return countingDown ? left : held;
      case WorkoutPhase.gap:
      case WorkoutPhase.resting:
        final left = _duration! - position;
        return (left.inMicroseconds / _second.inMicroseconds).ceil();
      case WorkoutPhase.tempoRep:
        return _rep;
      default:
        return null;
    }
  }

  int get _holdSeconds => (plan.style as HoldStyle).seconds;
  int get _paceSeconds => (plan.style as TempoStyle).paceSeconds;

  Duration? get _autoGap => switch (plan.style) {
    HoldStyle(:final autoAdvanceGapSeconds?) => _second * autoAdvanceGapSeconds,
    _ => null,
  };

  /// The gap runs from the end of the hold, so "relax" is spoken inside it.
  Duration get _relaxDuration {
    final relax = rules.timings.relax;
    final gap = _autoGap;
    return gap != null && !_isLastRep && gap < relax ? gap : relax;
  }

  Duration? get _gapAfterRelax {
    final gap = _autoGap;
    return gap == null ? null : gap - _relaxDuration;
  }
}

/// A point on a phase's timeline. Without a cue it only refreshes the display.
final class _Mark {
  const _Mark(this.offset, this.cue);

  final Duration offset;
  final Cue? cue;
}
