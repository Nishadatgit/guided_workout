import 'package:material_ui/material_ui.dart';

/// The app's own icons: one 24-unit grid, one rounded stroke.
enum AppGlyph {
  play,
  pause,
  check,
  chevron,
  grip,
  minus,
  plus,
  close,
  repeat,
  skip,
  exercises,
  history,
  settings,
  trash,
}

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.stroke = 2.25,
    this.color,
  });

  final AppGlyph glyph;
  final double size;

  /// In grid units, so it scales with [size].
  final double stroke;

  /// Defaults to the surrounding icon colour.
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(
      glyph,
      stroke,
      color ?? IconTheme.of(context).color ?? const Color(0xFF000000),
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.stroke, this.color);

  final AppGlyph glyph;
  final double stroke;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final path = _pathOf(glyph);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (glyph == AppGlyph.play) {
      canvas.drawPath(path, Paint()..color = color);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.stroke != stroke || old.color != color;
}

Path _pathOf(AppGlyph glyph) {
  final path = Path();
  void line(List<double> xy, {bool close = false}) {
    path.moveTo(xy[0], xy[1]);
    for (var i = 2; i < xy.length; i += 2) {
      path.lineTo(xy[i], xy[i + 1]);
    }
    if (close) path.close();
  }

  void circle(double x, double y, double r) =>
      path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

  // An arrow turning back on itself: nearly a full circle from nine o'clock.
  void turnBack(double radius, Offset end) => path
    ..moveTo(12 - radius, 12)
    ..arcToPoint(
      end,
      radius: Radius.circular(radius),
      largeArc: true,
      clockwise: false,
    );

  switch (glyph) {
    case AppGlyph.play:
      line([7, 4.8, 7, 19.2, 19, 12], close: true);
    case AppGlyph.pause:
      line([8.5, 6, 8.5, 18]);
      line([15.5, 6, 15.5, 18]);
    case AppGlyph.check:
      line([5, 12.5, 9.7, 17.2, 19, 7.5]);
    case AppGlyph.chevron:
      line([9, 5, 16, 12, 9, 19]);
    case AppGlyph.grip:
      line([6, 9.5, 18, 9.5]);
      line([6, 14.5, 18, 14.5]);
    case AppGlyph.minus:
      line([6, 12, 18, 12]);
    case AppGlyph.plus:
      line([12, 6, 12, 18]);
      line([6, 12, 18, 12]);
    case AppGlyph.close:
      line([6, 6, 18, 18]);
      line([18, 6, 6, 18]);
    case AppGlyph.repeat:
      turnBack(7.5, const Offset(6.9, 6.5));
      line([4.5, 4, 4.5, 8.2, 8.7, 8.2]);
    case AppGlyph.skip:
      line([6, 5.5, 14.5, 12, 6, 18.5], close: true);
      line([18.5, 5.5, 18.5, 18.5]);
    case AppGlyph.exercises:
      line([4, 9, 4, 15]);
      line([7.5, 6.5, 7.5, 17.5]);
      line([16.5, 6.5, 16.5, 17.5]);
      line([20, 9, 20, 15]);
      line([7.5, 12, 16.5, 12]);
    case AppGlyph.history:
      turnBack(8, const Offset(6.5, 6.2));
      line([4, 4.5, 4, 8.5, 8, 8.5]);
      line([12, 7.5, 12, 12, 15, 14]);
    case AppGlyph.settings:
      line([4, 8, 13, 8]);
      line([19, 8, 20, 8]);
      line([4, 16, 5, 16]);
      line([11, 16, 20, 16]);
      circle(16, 8, 2.6);
      circle(8, 16, 2.6);
    case AppGlyph.trash:
      line([5, 7, 19, 7]);
      line([10, 7, 10, 4.5, 14, 4.5, 14, 7]);
      line([7, 7, 8, 19.5, 16, 19.5, 17, 7]);
  }
  return path;
}
