import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/app/app.dart';
import 'package:holdfast/app/app_dependencies.dart';
import 'package:holdfast/core/haptics/haptics.dart';
import 'package:holdfast/core/theme/app_theme.dart';
import 'package:holdfast/core/time/monotonic_clock.dart';
import 'package:holdfast/features/exercises/domain/exercise.dart';
import 'package:holdfast/features/exercises/domain/exercise_repository.dart';
import 'package:holdfast/features/settings/domain/app_settings.dart';
import 'package:holdfast/features/settings/domain/settings_repository.dart';
import 'package:holdfast/features/voice/domain/voice_pack.dart';
import 'package:holdfast/features/workout/domain/engine/coaching_rules.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/presentation/workout_cubit.dart';
import 'package:holdfast/features/workout/presentation/workout_route.dart';
import 'package:holdfast/features/workout/presentation/workout_screen.dart';
import 'package:holdfast/features/workout/presentation/workout_words.dart';
import 'package:holdfast/l10n/app_localizations.dart';
import 'package:holdfast/l10n/app_localizations_en.dart';
import 'package:material_ui/material_ui.dart';

import 'workout_fakes.dart';

final en = AppLocalizationsEn();

/// Behaves as the real one does: an unknown id is not saved.
final class FakeExercises implements ExerciseRepository {
  FakeExercises([List<Exercise> exercises = const []]) {
    for (final exercise in exercises) {
      stored.add(exercise.copyWith(id: _nextId++));
    }
  }

  final stored = <Exercise>[];
  int _nextId = 1;
  bool isBroken = false;

  List<String> get names => [for (final each in stored) each.name];

  void _check() {
    if (isBroken) throw const FormatException('broken');
  }

  @override
  Future<List<Exercise>> all() async {
    _check();
    return [...stored];
  }

  @override
  Future<Exercise> save(Exercise exercise) async {
    _check();
    if (exercise.id == null) {
      final saved = exercise.copyWith(id: _nextId++);
      stored.add(saved);
      return saved;
    }
    final index = stored.indexWhere((each) => each.id == exercise.id);
    if (index >= 0) stored[index] = exercise;
    return exercise;
  }

  @override
  Future<void> delete(int id) async {
    _check();
    stored.removeWhere((each) => each.id == id);
  }

  @override
  Future<void> reorder(List<int> idsInOrder) async {
    _check();
    stored.sort(
      (a, b) => idsInOrder.indexOf(a.id!).compareTo(idsInOrder.indexOf(b.id!)),
    );
  }
}

final class FakeSettings implements SettingsRepository {
  FakeSettings([this.settings = const AppSettings()]);

  AppSettings settings;

  @override
  AppSettings load() => settings;
  @override
  Future<void> save(AppSettings settings) async => this.settings = settings;
}

VoicePack voicePack(String id, String name) => VoicePack(
  id: id,
  language: id,
  displayName: name,
  rules: const CoachingRules(),
  lines: const {},
);

const hold = WorkoutPlan(
  sets: 2,
  reps: 3,
  restSeconds: 20,
  style: HoldStyle(seconds: 10),
);
const tempo = WorkoutPlan(
  sets: 3,
  reps: 8,
  restSeconds: 60,
  style: TempoStyle(paceSeconds: 3),
);

final sampleExercises = [
  const Exercise(name: 'Hamstring stretch', plan: hold),
  const Exercise(
    name: 'Side plank',
    plan: WorkoutPlan(
      sets: 3,
      reps: 2,
      restSeconds: 45,
      style: HoldStyle(seconds: 30, autoAdvanceGapSeconds: 8),
    ),
  ),
  const Exercise(name: 'Slow squats', plan: tempo),
];

/// The whole app on fakes.
final class AppHarness {
  AppHarness({
    List<Exercise>? exercises,
    AppSettings settings = const AppSettings(),
    this.packs,
  }) : exercises = FakeExercises(exercises ?? sampleExercises),
       settings = FakeSettings(settings);

  final FakeExercises exercises;
  final FakeSettings settings;
  final List<VoicePack>? packs;
  final history = FakeHistory();
  final speaker = FakeSpeaker();
  final spokenBy = <String>[];

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      HoldfastApp(
        dependencies: AppDependencies(
          exercises: exercises,
          history: history,
          settings: settings,
          voicePacks: packs ?? [voicePack('en', 'English')],
          createSpeaker: (pack, _) {
            spokenBy.add(pack.id);
            return speaker;
          },
          createHost: (_) => FakeHost(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> goTo(WidgetTester tester, String destination) async {
  final navigation = find.byWidgetPredicate(
    (widget) => widget is NavigationBar || widget is NavigationRail,
  );
  await tester.tap(
    find.descendant(of: navigation, matching: find.text(destination)),
  );
  await tester.pumpAndSettle();
}

/// Follows the test's own time, which the workout's timers run on as well.
final class TesterClock implements MonotonicClock {
  TesterClock(this._tester) : _start = _tester.binding.clock.now();

  final WidgetTester _tester;
  final DateTime _start;

  @override
  Duration get now => _tester.binding.clock.now().difference(_start);
}

/// The workout screen alone, on the test's clock, over a page to return to.
final class WorkoutHarness {
  WorkoutHarness(this.tester);

  final WidgetTester tester;
  final speaker = FakeSpeaker();
  final host = FakeHost();
  final history = FakeHistory();
  late WorkoutCubit cubit;

  Future<void> open({
    WorkoutPlan plan = hold,
    Brightness brightness = Brightness.light,
    bool isReduced = false,
    double textScale = 1,
    bool haptics = true,
    Widget Function(Widget)? wrap,
  }) async {
    final exercise = Exercise(name: 'Hamstring stretch', plan: plan);
    cubit = WorkoutCubit(
      exercise: exercise,
      speaker: speaker,
      host: host,
      history: history,
      describe: (s) => lockScreenStatus(en, exercise.name, s),
      clock: TesterClock(tester),
    );
    final navigator = GlobalKey<NavigatorState>();
    final app = RepositoryProvider(
      create: (_) => Haptics(isEnabled: () => haptics),
      child: MaterialApp(
        navigatorKey: navigator,
        debugShowCheckedModeBanner: false,
        theme: appTheme(brightness),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: isReduced,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: const Scaffold(body: Text('home')),
      ),
    );
    await tester.pumpWidget(wrap?.call(app) ?? app);
    navigator.currentState!.push(
      workoutRoute(
        builder: (_) =>
            BlocProvider(create: (_) => cubit, child: const WorkoutScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// Lets time pass in frames, as it does on a phone.
  Future<void> run(Duration time) async {
    const frame = Duration(milliseconds: 50);
    for (var t = Duration.zero; t < time; t += frame) {
      await tester.pump(frame);
    }
  }

  Future<void> runUntil(bool Function() isReached) async {
    for (var i = 0; i < 12000 && !isReached(); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(isReached(), isTrue);
  }

  /// Removes the screen, so no timer outlives the test.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
  }
}

/// Records the haptic calls that reach the phone.
List<String> recordHaptics(WidgetTester tester) {
  final felt = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        felt.add('${call.arguments}'.split('.').last);
      }
      return null;
    },
  );
  return felt;
}

/// Tests draw text as boxes unless a font is loaded. Layout tests need the
/// real widths.
Future<void> loadAppFont() async {
  final font = File('assets/fonts/Archivo.ttf').readAsBytesSync();
  await (FontLoader(
    'Archivo',
  )..addFont(Future.value(ByteData.sublistView(font)))).load();
}

void setScreen(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}
