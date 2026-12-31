import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/rolling_number.dart';
import '../../../core/widgets/swap.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/engine/workout_snapshot.dart';

/// The centre of the screen: the number of the moment, or the sign that stands
/// in for it, as large as the space allows.
class WorkoutNumber extends StatelessWidget {
  const WorkoutNumber(this.snapshot, {super.key, required this.color});

  final WorkoutSnapshot snapshot;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final box = constraints.biggest;
      final (id, child) = _face(context, box);
      return Center(
        child: Swap(id: id, motion: SwapMotion.face, child: child),
      );
    },
  );

  (Object, Widget) _face(BuildContext context, Size box) {
    switch (snapshot.phase) {
      case WorkoutPhase.relaxing:
        return (
          AppGlyph.check,
          AppIcon(
            AppGlyph.check,
            size: _signSize(box),
            stroke: 2.4,
            color: color,
          ),
        );
      case WorkoutPhase.waiting:
        return (AppGlyph.chevron, _invitation(context, box));
      default:
    }
    final number = snapshot.number;
    // A hold starts at nothing, not at a huge zero.
    if (number == null || (number == 0)) return ('', const SizedBox.shrink());
    final digits = '$number'.length;
    return (
      digits,
      RollingNumber(number, style: _numberStyle(digits, box, color)),
    );
  }

  static double _signSize(Size box) =>
      math.min(box.width * .48, box.height * .62);

  Widget _invitation(BuildContext context, Size box) => SizedBox.fromSize(
    size: box,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            AppGlyph.chevron,
            size: _signSize(box),
            stroke: 2.4,
            color: color,
          ),
          Text(
            AppLocalizations.of(context).tapAnywhere,
            style: archivo(
              math.max(20, box.width * .067),
              weight: 750,
              tracking: -.01,
              color: color,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Fewer digits are drawn wider as well as larger, so the number always fills
/// the screen. The weight never changes, or a count would seem to pulse.
TextStyle _numberStyle(int digits, Size box, Color color) {
  final (width, size) = switch (digits) {
    1 => (125.0, 1.06),
    2 => (84.0, .815),
    _ => (66.0, .665),
  };
  TextStyle at(double fontSize) => archivo(
    fontSize,
    weight: 850,
    width: width,
    height: .8,
    tracking: -.045,
    color: color,
    tabular: true,
  );
  const sample = 100.0;
  final painter = TextPainter(
    text: TextSpan(text: '0' * digits, style: at(sample)),
    textDirection: TextDirection.ltr,
  )..layout();
  final widthPerSize = painter.width / sample;
  painter.dispose();
  return at(
    [
      box.width * size,
      box.width / widthPerSize,
      box.height * 1.2,
    ].reduce(math.min),
  );
}
