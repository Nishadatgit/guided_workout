import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// How the reps of the set stand: [done] of them, and [progress] into the one
/// at index [current].
@immutable
final class RepFill {
  const RepFill({
    required this.done,
    required this.current,
    required this.progress,
  });

  final int done;
  final int current;
  final double progress;

  @override
  bool operator ==(Object other) =>
      other is RepFill &&
      other.done == done &&
      other.current == current &&
      other.progress == progress;

  @override
  int get hashCode => Object.hash(done, current, progress);
}

/// One bar per rep of the set, filling as the rep goes.
class RepBarsPainter extends CustomPainter {
  RepBarsPainter(this.fill, {required this.reps, required this.ink})
    : super(repaint: fill);

  final ValueListenable<RepFill> fill;
  final int reps;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / reps;
    final gap = math.min(5.0, slot * .3);
    final width = (size.width - gap * (reps - 1)) / reps;
    final radius = Radius.circular(math.min(width, size.height) / 2);
    for (var i = 0; i < reps; i++) {
      final box = Offset(i * (width + gap), 0) & Size(width, size.height);
      final shape = RRect.fromRectAndRadius(box, radius);
      canvas.drawRRect(shape, Paint()..color = ink.withValues(alpha: .2));
      final filled = _fillOf(i);
      if (filled == 0) continue;
      canvas
        ..save()
        ..clipRRect(shape)
        ..drawRRect(
          shape.shift(Offset((filled - 1) * width, 0)),
          Paint()..color = ink,
        )
        ..restore();
    }
  }

  double _fillOf(int index) {
    final RepFill(:done, :current, :progress) = fill.value;
    if (index < done) return 1;
    return index == current ? progress : 0;
  }

  @override
  bool shouldRepaint(RepBarsPainter old) =>
      old.fill != fill || old.reps != reps || old.ink != ink;
}
