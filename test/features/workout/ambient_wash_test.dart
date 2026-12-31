import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/core/theme/ambient_palette.dart';
import 'package:holdfast/features/workout/presentation/ambient_wash.dart';

void main() {
  AmbientLook light(AmbientMood mood) => AmbientLook(mood, Brightness.light);
  final ready = light(AmbientMood.ready);
  final hold = light(AmbientMood.hold);
  final wait = light(AmbientMood.wait);

  /// Frames until the wash is over, checking that it only ever moves forward.
  int framesToFinish(AmbientWash wash) {
    var frames = 0;
    var last = wash.progress;
    while (wash.isRunning) {
      wash.advance(.01);
      expect(wash.progress, greaterThanOrEqualTo(last));
      last = wash.progress;
      frames++;
    }
    return frames;
  }

  test('a new look washes in over 1.4 seconds, slow at both ends', () {
    final wash = AmbientWash(ready)..aimAt(hold);
    expect(wash.to, ready);
    wash.advance(.01);
    expect((wash.from, wash.to, wash.progress), (ready, hold, 0));
    wash.advance(.14);
    expect(wash.progress, closeTo(.028, .001));
    expect(framesToFinish(wash), closeTo(126, 1));
    expect(wash.progress, 1);
  });

  test('asking for the same look again changes nothing', () {
    final wash = AmbientWash(ready)
      ..aimAt(light(AmbientMood.ready))
      ..advance(.01);
    expect(wash.isRunning, isFalse);
    wash
      ..aimAt(hold)
      ..advance(.01)
      ..advance(.5);
    final progress = wash.progress;
    wash.aimAt(light(AmbientMood.hold));
    expect((wash.from, wash.progress), (ready, progress));
    framesToFinish(wash);
    wash
      ..aimAt(hold)
      ..advance(.01);
    expect(wash.isRunning, isFalse);
  });

  test('a change during a wash waits, hurries it, and loses no colour', () {
    final wash = AmbientWash(ready)
      ..aimAt(hold)
      ..advance(.01)
      ..advance(.7);
    final progress = wash.progress;
    wash.aimAt(wait);
    expect((wash.to, wash.progress), (hold, progress), reason: 'no jump');

    var time = 0.0;
    while (wash.to == hold) {
      wash.advance(.01);
      time += .01;
    }
    expect(time, closeTo(.2, .02), reason: 'half of the hurried length');
    expect((wash.from, wash.to, wash.progress), (hold, wait, 0));
  });

  test('of several changes during a wash only the last is kept', () {
    final wash = AmbientWash(ready)
      ..aimAt(hold)
      ..advance(.01)
      ..advance(.3)
      ..aimAt(wait)
      ..aimAt(hold);
    framesToFinish(wash);
    expect((wash.to, wash.isRunning), (hold, false));
  });

  test('a new theme is a new look', () {
    final wash = AmbientWash(hold)
      ..aimAt(const AmbientLook(AmbientMood.hold, Brightness.dark))
      ..advance(.01);
    expect(wash.isRunning, isTrue);
  });

  test('jumping skips the wash', () {
    final wash = AmbientWash(ready)
      ..aimAt(hold)
      ..advance(.01)
      ..jumpTo(wait)
      ..advance(.01);
    expect((wash.to, wash.isRunning), (wait, false));
  });
}
