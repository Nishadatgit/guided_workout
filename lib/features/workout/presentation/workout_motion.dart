import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/theme/ambient_palette.dart';
import '../domain/engine/workout_plan.dart';
import '../domain/engine/workout_snapshot.dart';
import 'ambient_wash.dart';
import 'rep_bars.dart';

AmbientMood moodOf(WorkoutPhase phase) => switch (phase) {
  WorkoutPhase.idle ||
  WorkoutPhase.ready ||
  WorkoutPhase.countdown ||
  WorkoutPhase.setIntro => AmbientMood.ready,
  WorkoutPhase.repIntro ||
  WorkoutPhase.holding ||
  WorkoutPhase.tempoRep => AmbientMood.hold,
  WorkoutPhase.relaxing ||
  WorkoutPhase.waiting ||
  WorkoutPhase.gap => AmbientMood.wait,
  WorkoutPhase.resting ||
  WorkoutPhase.complete ||
  WorkoutPhase.stopped => AmbientMood.rest,
};

/// How strongly the colours burn, 0 to 1. A hold deepens as it goes, tempo
/// steps up with each rep, waiting breathes and a rest eases off.
double ambientEnergy(
  WorkoutSnapshot snapshot,
  RepStyle style, {
  required double breath,
}) => switch (snapshot.phase) {
  WorkoutPhase.holding => repProgress(snapshot, style),
  WorkoutPhase.tempoRep => snapshot.rep / snapshot.reps,
  WorkoutPhase.waiting => .35 + .35 * breath,
  WorkoutPhase.resting =>
    1 - math.min(1, _seconds(snapshot.elapsed) / _seconds(snapshot.duration!)),
  _ => .4,
};

/// How far the current rep has got, 0 to 1. A hold is full on its last counted
/// second, before the short tail in which that number is spoken.
double repProgress(WorkoutSnapshot snapshot, RepStyle style) {
  final length = switch ((snapshot.phase, style)) {
    (WorkoutPhase.holding, HoldStyle(:final seconds)) => seconds,
    (WorkoutPhase.tempoRep, TempoStyle(:final paceSeconds)) => paceSeconds,
    _ => null,
  };
  if (length == null) return 0;
  return math.min(1, _seconds(snapshot.elapsed) / length);
}

double _seconds(Duration duration) =>
    duration.inMicroseconds / Duration.microsecondsPerSecond;

/// Everything on the workout screen that moves every frame, on one ticker.
/// Listeners hear of the ambient field; [reps] has listeners of its own.
///
/// The position always comes from the workout's own clock through [_read].
/// Nothing here keeps time, so nothing here can drift.
final class WorkoutMotion extends ChangeNotifier {
  WorkoutMotion({
    required TickerProvider vsync,
    required this._read,
    required this._style,
    required AmbientLook look,
  }) : wash = AmbientWash(look) {
    _ticker = vsync.createTicker(_onTick);
    reps = ValueNotifier(_repFill(_read()));
  }

  /// The shader repeats after this much flow, so starting over leaves no seam
  /// and the number stays small enough to be exact on any phone.
  static const flowPeriod = 200 * math.pi;
  static const _flowSpeed = 2.2;
  static const _pausedFlowSpeed = .25;
  static const _stillEnergy = .5;

  final WorkoutSnapshot Function() _read;
  final RepStyle _style;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  bool _isReduced = false;
  double _breathing = 0;
  double _flow = 8;
  double _energy = 0;

  final AmbientWash wash;
  late final ValueNotifier<RepFill> reps;

  double get flow => _flow;
  double get energy => _energy;

  /// Call when the workout's state or the look of the screen changed.
  void update({required AmbientLook look, required bool isReduced}) {
    _isReduced = isReduced;
    if (isReduced) {
      wash.jumpTo(look);
      _energy = _stillEnergy;
      notifyListeners();
    } else {
      wash.aimAt(look);
    }
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  // Flutter stops the frames, and with them this, while the app is hidden.
  void _onTick(Duration now) {
    // After a stall everything carries on from where it was, not far ahead.
    final dt = math.min(.05, _seconds(now - _lastTick));
    _lastTick = now;
    final snapshot = _read();
    reps.value = _repFill(snapshot);

    if (_isReduced) {
      if (_isStill(snapshot)) _ticker.stop();
      return;
    }
    wash.advance(dt);
    _breathing += dt * 1.1;
    final goal = ambientEnergy(snapshot, _style, breath: math.sin(_breathing));
    _energy += (goal - _energy) * (1 - math.exp(-dt * 1.8));
    _flow += dt * (snapshot.isPaused ? _pausedFlowSpeed : _flowSpeed);
    _flow %= flowPeriod;
    notifyListeners();
  }

  /// Whether the rep bars, all that moves with reduced motion, stand still
  /// until the next [update].
  static bool _isStill(WorkoutSnapshot snapshot) =>
      snapshot.isPaused ||
      switch (snapshot.phase) {
        WorkoutPhase.holding || WorkoutPhase.tempoRep => false,
        _ => true,
      };

  RepFill _repFill(WorkoutSnapshot snapshot) => RepFill(
    done: snapshot.completedReps - (snapshot.set - 1) * snapshot.reps,
    current: snapshot.rep - 1,
    progress: repProgress(snapshot, _style),
  );

  @override
  void dispose() {
    _ticker.dispose();
    reps.dispose();
    super.dispose();
  }
}
