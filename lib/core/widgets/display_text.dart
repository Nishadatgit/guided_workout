import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Large text that wraps between words, and shrinks rather than break one that
/// is wider than the space.
class DisplayText extends StatelessWidget {
  const DisplayText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        var widest = 0.0;
        for (final word in text.split(RegExp(r'\s+'))) {
          final painter = TextPainter(
            text: TextSpan(text: word, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout();
          widest = math.max(widest, painter.width);
          painter.dispose();
        }
        // A hair under, so rounding cannot push the word onto two lines.
        final fit = math.min(1.0, constraints.maxWidth * .99 / widest);
        return Text(
          text,
          style: style.copyWith(
            fontSize: style.fontSize! * fit,
            letterSpacing: (style.letterSpacing ?? 0) * fit,
          ),
        );
      },
    );
  }
}
