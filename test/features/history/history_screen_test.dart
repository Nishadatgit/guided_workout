import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/core/widgets/rep_marks.dart';
import 'package:holdfast/features/history/domain/session_record.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  SessionRecord record(String name, DateTime at, {int completed = 6}) =>
      SessionRecord(
        exerciseName: name,
        finishedAt: at,
        sets: 2,
        repsPerSet: 3,
        completedReps: completed,
      );

  Future<void> open(WidgetTester tester, AppHarness app) async {
    await app.pump(tester);
    await goTo(tester, en.historyTitle);
  }

  testWidgets('sessions stand under their day', (tester) async {
    final app = AppHarness();
    final now = DateTime.now();
    await app.history.add(record('Plank', now));
    await app.history.add(
      record(
        'Bridge',
        DateTime(now.year, now.month, now.day - 1, 12),
        completed: 4,
      ),
    );
    await app.history.add(record('Squat', DateTime(2020, 12, 25, 7, 10)));
    await open(tester, app);
    expect(find.text(en.today), findsOneWidget);
    expect(find.text(en.yesterday), findsOneWidget);
    expect(find.text('Friday, December 25, 2020'), findsOneWidget);
    expect(find.text('4 of 6 reps, stopped early'), findsOneWidget);
    expect(find.text('2 sets, 6 reps'), findsNWidgets(2));
  });

  testWidgets('an empty history says how to fill it', (tester) async {
    await open(tester, AppHarness());
    expect(find.text(en.emptyHistoryBody), findsOneWidget);
  });

  testWidgets('a swiped session can be brought back', (tester) async {
    final app = AppHarness();
    await app.history.add(record('Plank', DateTime.now()));
    await open(tester, app);
    await tester.drag(find.text('Plank'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(app.history.records, isEmpty);
    await tester.tap(find.text(en.undo));
    await tester.pumpAndSettle();
    expect(find.text('Plank'), findsOneWidget);
  });

  test('a thousand reps become a bar per set, inside the width', () {
    RepMarks marks(int sets, int reps, int completed) => RepMarks(
      sets: sets,
      reps: reps,
      completed: completed,
      markSize: const Size(9, 16),
      done: Colors.black,
      notDone: Colors.white,
    );
    expect(marks(3, 8, 0).layOut(350), hasLength(24));

    for (final (sets, reps) in [(20, 50), (1, 50), (20, 1), (20, 5)]) {
      for (final width in [280.0, 600.0]) {
        for (final mark in marks(sets, reps, 0).layOut(width)) {
          expect(mark.box.right, lessThanOrEqualTo(width + .01));
          expect(mark.box.bottom, lessThan(110));
        }
      }
    }
    final bars = marks(20, 50, 430).layOut(350);
    expect(bars, hasLength(20));
    expect(bars[7].filled, 1);
    expect(bars[8].filled, closeTo(.6, .001));
    expect(bars[9].filled, 0);
  });
}
