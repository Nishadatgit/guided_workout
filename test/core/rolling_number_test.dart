import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/core/theme/app_theme.dart';
import 'package:holdfast/core/widgets/rolling_number.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final style = archivo(200, weight: 850, height: .8, tabular: true);

  Future<void> show(WidgetTester tester, int number, {bool isStill = false}) =>
      tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: isStill),
            child: Center(child: RollingNumber(number, style: style)),
          ),
        ),
      );

  double opacityOf(WidgetTester tester, String digit) => tester
      .widget<Opacity>(
        find.ancestor(of: find.text(digit), matching: find.byType(Opacity)),
      )
      .opacity;

  testWidgets('only the digit that changed moves or repaints', (tester) async {
    await show(tester, 23);
    final two = tester.getRect(find.text('2'));
    final three = tester.getRect(find.text('3'));
    final layer = tester.renderObject<RenderRepaintBoundary>(
      find
          .ancestor(
            of: find.text('2'),
            matching: find.byWidgetPredicate((w) => w is RepaintBoundary),
          )
          .first,
    );
    layer.debugResetMetrics();

    await show(tester, 24);
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getRect(find.text('2')), two);
    expect(tester.getRect(find.text('3')).top, lessThan(three.top));
    expect(opacityOf(tester, '3'), inExclusiveRange(0, 1));
    expect(opacityOf(tester, '4'), 0, reason: 'waits for the 3 to clear');

    await tester.pump(const Duration(milliseconds: 60));
    expect(opacityOf(tester, '3'), 0);
    expect(opacityOf(tester, '4'), greaterThan(0));
    expect(tester.getRect(find.text('4')).top, greaterThan(three.top));
    expect(layer.debugAsymmetricPaintCount, 0);

    await tester.pump(const Duration(milliseconds: 270));
    await tester.pump();
    expect(find.text('3'), findsNothing);
    expect(tester.getRect(find.text('4')).top, three.top);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a change cut short carries on from where it was', (
    tester,
  ) async {
    await show(tester, 3);
    await show(tester, 4);
    await tester.pump(const Duration(milliseconds: 100));
    final top = tester.getRect(find.text('4')).top;
    final opacity = opacityOf(tester, '4');
    expect(opacity, inExclusiveRange(0, 1));
    await show(tester, 5);
    expect(tester.getRect(find.text('4')).top, closeTo(top, .01));
    expect(opacityOf(tester, '4'), closeTo(opacity, .001));
    expect(find.text('3'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('4'), findsNothing);
  });

  testWidgets('a change before the new digit showed still sees off the old', (
    tester,
  ) async {
    await show(tester, 3);
    await show(tester, 4);
    await tester.pump(const Duration(milliseconds: 50));
    final opacity = opacityOf(tester, '3');
    expect(opacity, inExclusiveRange(0, 1));
    await show(tester, 5);
    expect(opacityOf(tester, '3'), closeTo(opacity, .001));
    expect(find.text('4'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('3'), findsNothing);
    expect(opacityOf(tester, '5'), 1);
  });

  testWidgets('with reduced motion it just changes', (tester) async {
    await show(tester, 23, isStill: true);
    await show(tester, 24, isStill: true);
    expect(find.text('3'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
