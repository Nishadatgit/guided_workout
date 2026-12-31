import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/core/theme/ambient_palette.dart';
import 'package:holdfast/core/theme/app_colors.dart';
import 'package:holdfast/features/workout/presentation/ambient_field.dart';
import 'package:holdfast/features/workout/presentation/workout_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/engine_harness.dart';

void main() {
  double contrast(Color a, Color b) {
    final (x, y) = (a.computeLuminance() + .05, b.computeLuminance() + .05);
    return x > y ? x / y : y / x;
  }

  List<Color> colorsOf(AmbientLook look) {
    final (a, b, c, d) = look.palette;
    return [a, b, c, d];
  }

  for (final (brightness, colors) in [
    (Brightness.light, AppColors.light),
    (Brightness.dark, AppColors.dark),
  ]) {
    test('text is legible on every ${brightness.name} colour', () {
      for (final mood in AmbientMood.values) {
        for (final color in colorsOf(AmbientLook(mood, brightness))) {
          expect(
            contrast(colors.ink, color),
            greaterThanOrEqualTo(4.5),
            reason: '$mood $color',
          );
          // The round buttons let the field shine through.
          final veil = brightness == Brightness.light
              ? colors.line
              : colors.ground;
          expect(
            contrast(
              colors.ink,
              Color.alphaBlend(veil.withValues(alpha: .55), color),
            ),
            greaterThanOrEqualTo(4.5),
            reason: 'control on $mood $color',
          );
        }
        // The bright edge of a wash, at its brightest.
        final (_, vivid, _, _) = AmbientLook(mood, brightness).palette;
        final (glow, share) = brightness == Brightness.light
            ? (const Color(0xFFFFFBF2), .46)
            : (
                Color.from(
                  alpha: 1,
                  red: (vivid.r * 1.5).clamp(0, 1),
                  green: (vivid.g * 1.5).clamp(0, 1),
                  blue: (vivid.b * 1.5).clamp(0, 1),
                ),
                .34,
              );
        expect(
          contrast(colors.ink, Color.lerp(vivid, glow, share)!),
          greaterThanOrEqualTo(3),
          reason: 'edge of $mood',
        );
      }
    });
  }

  const size = Size(60, 120);

  /// Paints one frame, [seconds] into a wash from [from] to [to].
  Future<ByteData> render(
    WidgetTester tester,
    AmbientMood from,
    AmbientMood to, {
    required double seconds,
    bool withShader = true,
  }) async {
    final harness = EngineHarness(hold);
    final motion = WorkoutMotion(
      vsync: tester,
      read: () => harness.snapshot,
      style: hold.style,
      look: AmbientLook(from, Brightness.light),
    );
    motion.wash
      ..aimAt(AmbientLook(to, Brightness.light))
      ..advance(.001)
      ..advance(seconds);
    final data = await tester.runAsync(() async {
      final program = withShader ? await AmbientProgram.load() : null;
      final recorder = ui.PictureRecorder();
      AmbientPainter(
        motion,
        program?.fragmentShader(),
      ).paint(Canvas(recorder), size);
      final image = await recorder.endRecording().toImage(60, 120);
      return image.toByteData();
    });
    motion.dispose();
    return data!;
  }

  /// Average colour of a band across the screen.
  Color band(ByteData pixels, int top) {
    var (r, g, b) = (0, 0, 0);
    for (var y = top; y < top + 10; y++) {
      for (var x = 0; x < 60; x++) {
        final i = (y * 60 + x) * 4;
        r += pixels.getUint8(i);
        g += pixels.getUint8(i + 1);
        b += pixels.getUint8(i + 2);
      }
    }
    return Color.fromARGB(255, r ~/ 600, g ~/ 600, b ~/ 600);
  }

  testWidgets('a hold rises from below and relaxing falls from above', (
    tester,
  ) async {
    final rising = await render(
      tester,
      AmbientMood.wait,
      AmbientMood.hold,
      seconds: .6,
    );
    expect(band(rising, 110).r, greaterThan(band(rising, 0).r + .1));
    final falling = await render(
      tester,
      AmbientMood.hold,
      AmbientMood.wait,
      seconds: .6,
    );
    expect(band(falling, 0).b, greaterThan(band(falling, 110).b + .1));
  });

  testWidgets('a wash starts and ends without a jump', (tester) async {
    Future<ByteData> at(double seconds) =>
        render(tester, AmbientMood.wait, AmbientMood.hold, seconds: seconds);
    final before = await render(
      tester,
      AmbientMood.wait,
      AmbientMood.wait,
      seconds: 0,
    );
    for (final (a, b) in [
      (before, await at(0)),
      (await at(1.399), await at(1.4)),
    ]) {
      for (var i = 0; i < a.lengthInBytes; i++) {
        expect(a.getUint8(i), closeTo(b.getUint8(i), 3));
      }
    }
  });

  testWidgets('without the shader there is a gradient, never a blank', (
    tester,
  ) async {
    final pixels = await render(
      tester,
      AmbientMood.hold,
      AmbientMood.hold,
      seconds: 0,
      withShader: false,
    );
    expect(pixels.getUint8(3), 255);
    expect(band(pixels, 0), isNot(band(pixels, 110)));
  });
}
