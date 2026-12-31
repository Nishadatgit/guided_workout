import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// One mark per rep, grouped by set.
///
/// A workout can have a thousand reps. When single marks would no longer fit
/// their row, or would run over [maxRows], each set becomes one bar, filled as
/// far as it got.
class RepMarks extends StatelessWidget {
  const RepMarks({
    super.key,
    required this.sets,
    required this.reps,
    required this.completed,
    required this.markSize,
    required this.done,
    required this.notDone,
    this.setGap = 12,
    this.maxRows = 2,
    this.growth,
  });

  final int sets;
  final int reps;
  final int completed;
  final Size markSize;
  final Color done;
  final Color notDone;
  final double setGap;
  final int maxRows;

  /// Marks rise one after another as this goes from 0 to 1. Null shows them.
  final Animation<double>? growth;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final marks = layOut(constraints.maxWidth);
        return CustomPaint(
          size: Size(constraints.maxWidth, marks.last.box.bottom),
          painter: _MarksPainter(marks, done, notDone, growth),
        );
      },
    ),
  );

  @visibleForTesting
  List<RepMark> layOut(double width) {
    final gap = markSize.width / 3;
    final setWidth = reps * (markSize.width + gap) - gap;
    final perRow = ((width + setGap) / (setWidth + setGap)).floor();
    final fits = perRow > 0 && (sets / perRow).ceil() <= maxRows;
    return fits ? _eachRep(perRow, setWidth, gap) : _eachSet(width);
  }

  Offset _setOrigin(int set, int perRow, double setWidth) => Offset(
    (set % perRow) * (setWidth + setGap),
    (set ~/ perRow) * (markSize.height + setGap * .75),
  );

  List<RepMark> _eachRep(int perRow, double setWidth, double gap) => [
    for (var set = 0; set < sets; set++)
      for (var rep = 0; rep < reps; rep++)
        RepMark(
          _setOrigin(
                set,
                perRow,
                setWidth,
              ).translate(rep * (markSize.width + gap), 0) &
              markSize,
          set * reps + rep < completed ? 1 : 0,
        ),
  ];

  List<RepMark> _eachSet(double width) {
    final perRow = math.min(sets, 5);
    final setWidth = (width - (perRow - 1) * setGap) / perRow;
    return [
      for (var set = 0; set < sets; set++)
        RepMark(
          _setOrigin(set, perRow, setWidth) & Size(setWidth, markSize.height),
          ((completed - set * reps) / reps).clamp(0, 1),
        ),
    ];
  }
}

@immutable
final class RepMark {
  const RepMark(this.box, this.filled);

  final Rect box;
  final double filled;
}

class _MarksPainter extends CustomPainter {
  _MarksPainter(this.marks, this.done, this.notDone, this.growth)
    : super(repaint: growth);

  final List<RepMark> marks;
  final Color done;
  final Color notDone;
  final Animation<double>? growth;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = growth?.value ?? 1;
    // Each mark takes 40% of the time; the starts share out the rest.
    final stagger = .6 / marks.length;
    for (final (i, mark) in marks.indexed) {
      final grown = const Cubic(
        .16,
        1,
        .3,
        1,
      ).transform(((progress - i * stagger) / .4).clamp(0, 1));
      if (grown == 0) continue;
      final box = Rect.fromLTRB(
        mark.box.left,
        mark.box.bottom - mark.box.height * grown,
        mark.box.right,
        mark.box.bottom,
      );
      final shape = RRect.fromRectAndRadius(
        box,
        Radius.circular(math.min(mark.box.width, mark.box.height) / 3),
      );
      if (mark.filled < 1) canvas.drawRRect(shape, Paint()..color = notDone);
      if (mark.filled > 0) {
        canvas
          ..save()
          ..clipRRect(shape)
          ..drawRect(
            Rect.fromLTWH(
              box.left,
              box.top,
              box.width * mark.filled,
              box.height,
            ),
            Paint()..color = done,
          )
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.marks != marks || old.done != done || old.notDone != notDone;
}
