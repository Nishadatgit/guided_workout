import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/settings/domain/app_settings.dart';
import 'package:holdfast/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  Future<void> open(WidgetTester tester, AppHarness app) async {
    await app.pump(tester);
    await goTo(tester, en.settingsTitle);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('a voice that was only registered can be chosen and heard', (
    tester,
  ) async {
    final app = AppHarness(
      packs: [voicePack('en', 'English'), voicePack('ml', 'മലയാളം')],
    );
    await open(tester, app);
    await tap(tester, en.voice);
    await tap(tester, 'മലയാളം');
    expect(app.settings.settings.voicePackId, 'ml');
    expect(app.settings.settings.languageCode, isNull);
    expect(find.text(en.voice), findsOneWidget, reason: 'still in English');

    await goTo(tester, en.exercisesTitle);
    await tester.tap(
      find.bySemanticsLabel(en.startExercise('Hamstring stretch')),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(app.spokenBy, ['ml']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('every translation is offered in its own language', (
    tester,
  ) async {
    final app = AppHarness();
    await open(tester, app);
    await tap(tester, en.appLanguage);
    expect(find.text(en.sameAsPhone), findsNWidgets(2));
    for (final locale in AppLocalizations.supportedLocales) {
      expect(
        find.text(lookupAppLocalizations(locale).languageName),
        findsWidgets,
      );
    }
    await tap(tester, en.languageName);
    expect(app.settings.settings.languageCode, 'en');
  });

  testWidgets('dark is applied at once', (tester) async {
    final app = AppHarness();
    await open(tester, app);
    await tap(tester, en.themeDark);
    expect(app.settings.settings.themeMode, AppThemeMode.dark);
    final context = tester.element(find.text(en.appearance));
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgets('switches are saved', (tester) async {
    final app = AppHarness();
    await open(tester, app);
    await tap(tester, en.vibration);
    await tap(tester, en.keepScreenOn);
    expect(app.settings.settings.haptics, isFalse);
    expect(app.settings.settings.keepScreenOn, isFalse);
  });

  testWidgets(
    'only an iPhone has to choose between music and buttons',
    (tester) async {
      await open(tester, AppHarness());
      final isIos = defaultTargetPlatform == TargetPlatform.iOS;
      expect(
        find.text(en.playAlongsideMusic),
        isIos ? findsOneWidget : findsNothing,
      );
      if (!isIos) return;
      await tap(tester, en.playAlongsideMusic);
      expect(find.text(en.playAlongsideMusicOff), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
