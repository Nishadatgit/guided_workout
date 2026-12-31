import 'package:material_ui/material_ui.dart';

import 'swap.dart';

/// A number that changes digit by digit, like a counter. A digit that stays the
/// same neither moves nor repaints. Meant for numbers with a fixed digit count;
/// put it in a [Swap] keyed by the count for the rest.
class RollingNumber extends StatelessWidget {
  const RollingNumber(this.value, {super.key, required this.style});

  final int value;

  /// Needs tabular figures, or neighbours would shift.
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final digits = value.toString().split('');
    return Semantics(
      label: '$value',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        children: [
          for (final digit in digits)
            RepaintBoundary(
              child: Swap(
                id: digit,
                motion: SwapMotion.digit,
                child: Text(
                  digit,
                  style: style,
                  textScaler: TextScaler.noScaling,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
