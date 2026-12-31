import 'dart:math' as math;

import '../../../core/theme/ambient_palette.dart';

/// Carries the field from one look to the next, one wash at a time.
///
/// A look asked for in the middle of a wash waits for it and hurries it along.
/// Only the latest one waits, so the field never lags behind by more than one.
final class AmbientWash {
  AmbientWash(AmbientLook look) : _from = look, _to = look, _wanted = look;

  static const seconds = 1.4;
  static const hurriedSeconds = .4;

  AmbientLook _from;
  AmbientLook _to;
  AmbientLook _wanted;
  double _time = 1;

  AmbientLook get from => _from;
  AmbientLook get to => _to;
  bool get isRunning => _time < 1;

  /// How far the front has travelled, 0 to 1, slow at both ends.
  double get progress => _time * _time * (3 - 2 * _time);

  void aimAt(AmbientLook look) => _wanted = look;

  void jumpTo(AmbientLook look) {
    _from = _to = _wanted = look;
    _time = 1;
  }

  void advance(double seconds) {
    if (isRunning) {
      final length = _wanted == _to ? AmbientWash.seconds : hurriedSeconds;
      _time = math.min(1, _time + seconds / length);
    }
    if (!isRunning && _wanted != _to) {
      _from = _to;
      _to = _wanted;
      _time = 0;
    }
  }
}
