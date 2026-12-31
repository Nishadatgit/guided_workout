import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/ambient_palette.dart';
import 'ambient_wash.dart';
import 'workout_motion.dart';

/// The compiled shader. Loaded once and kept, as every workout needs it.
abstract final class AmbientProgram {
  static Future<ui.FragmentProgram?>? _loading;

  /// Null on a phone that cannot run it.
  static Future<ui.FragmentProgram?> load() => _loading ??= _load();

  static Future<ui.FragmentProgram?> _load() async {
    try {
      return await ui.FragmentProgram.fromAsset('shaders/ambient.frag');
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'workout',
          context: ErrorDescription('while loading the ambient field'),
        ),
      );
      return null;
    }
  }
}

/// The living background of a workout. Until the shader is there, a plain
/// gradient of the same colours stands in.
class AmbientField extends StatefulWidget {
  const AmbientField(this.motion, {super.key});

  final WorkoutMotion motion;

  @override
  State<AmbientField> createState() => _AmbientFieldState();
}

class _AmbientFieldState extends State<AmbientField> {
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final program = await AmbientProgram.load();
    if (mounted && program != null) {
      setState(() => _shader = program.fragmentShader());
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: AmbientPainter(widget.motion, _shader)),
  );
}

class AmbientPainter extends CustomPainter {
  AmbientPainter(this.motion, this.shader) : super(repaint: motion);

  final WorkoutMotion motion;
  final ui.FragmentShader? shader;
  final _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = this.shader;
    if (shader == null) {
      _paint.shader = _gradient.createShader(Offset.zero & size);
    } else {
      _setUniforms(shader, size);
      _paint.shader = shader;
    }
    canvas.drawRect(Offset.zero & size, _paint);
  }

  /// In the order the shader declares them.
  void _setUniforms(ui.FragmentShader shader, Size size) {
    final wash = motion.wash;
    var i = 0;
    void put(double value) => shader.setFloat(i++, value);
    void putColor(Color color) {
      put(color.r);
      put(color.g);
      put(color.b);
    }

    void putPalette(AmbientPalette palette) {
      putColor(palette.$1);
      putColor(palette.$2);
      putColor(palette.$3);
      putColor(palette.$4);
    }

    put(size.width);
    put(size.height);
    put(wash.to.mood.from.dx);
    put(wash.to.mood.from.dy);
    put(motion.flow);
    put(motion.energy);
    put(wash.progress);
    put(wash.to.isLight ? 1 : 0);
    putPalette(wash.from.palette);
    putPalette(wash.to.palette);
  }

  LinearGradient get _gradient {
    final AmbientWash(:from, :to, :progress) = motion.wash;
    final (a, b, c, d) = from.palette;
    final (e, f, g, h) = to.palette;
    Color mix(Color old, Color next) => Color.lerp(old, next, progress)!;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [mix(d, h), mix(a, e), mix(b, f), mix(c, g)],
    );
  }

  @override
  bool shouldRepaint(AmbientPainter old) =>
      old.motion != motion || old.shader != shader;
}
