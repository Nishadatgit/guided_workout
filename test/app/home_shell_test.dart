import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/workout/presentation/workout_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

void main() {
  testWidgets('start opens the workout for that exercise', (tester) async {
    final app = AppHarness();
    await app.pump(tester);
    await tester.tap(find.bySemanticsLabel(en.startExercise('Slow squats')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(WorkoutScreen), findsOneWidget);
    expect(find.text('Slow squats'), findsOneWidget);
    expect(app.spokenBy, ['en']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a wide screen moves the destinations to the side', (
    tester,
  ) async {
    setScreen(tester, const Size(800, 1280));
    await AppHarness().pump(tester);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('controls are large enough, labelled and legible', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await loadAppFont();
    setScreen(tester, const Size(360, 800));
    await AppHarness().pump(tester);
    Future<void> check() async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }

    await check();
    await tester.tap(find.text('Side plank'));
    await tester.pumpAndSettle();
    await check();
    await tester.tap(find.bySemanticsLabel(en.close));
    await tester.pumpAndSettle();
    await goTo(tester, en.settingsTitle);
    await check();
    semantics.dispose();
  });
}
