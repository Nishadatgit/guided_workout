import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_dependencies.dart';
import 'core/data/app_database.dart';
import 'features/exercises/data/sqflite_exercise_repository.dart';
import 'features/history/data/sqflite_history_repository.dart';
import 'features/settings/data/preferences_settings_repository.dart';
import 'features/settings/domain/settings_repository.dart';
import 'features/voice/data/asset_voice_pack_repository.dart';
import 'features/voice/data/clip_cue_speaker.dart';
import 'features/workout/data/media_session_workout_host.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android before 15 keeps a solid bar under the app unless asked.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final settings = await PreferencesSettingsRepository.open();
  final (database, voicePacks, host) = await (
    openAppDatabase(),
    AssetVoicePackRepository(rootBundle).all(),
    _openHost(settings),
  ).wait;

  runApp(
    HoldfastApp(
      dependencies: AppDependencies(
        exercises: SqfliteExerciseRepository(database),
        history: SqfliteHistoryRepository(database),
        settings: settings,
        voicePacks: voicePacks,
        createSpeaker: (pack, settings) => ClipCueSpeaker.system(
          pack: pack,
          playAlongsideMusic: settings.playAlongsideMusic,
        ),
        // The phone allows an app one media session, so workouts share it.
        createHost: (_) => host,
      ),
    ),
  );
}

Future<MediaSessionWorkoutHost> _openHost(SettingsRepository settings) =>
    MediaSessionWorkoutHost.initialize(
      notificationChannelName: _words(settings).appTitle,
      labels: () {
        final words = _words(settings);
        return WorkoutHostLabels(
          pause: words.pause,
          resume: words.resume,
          next: words.nextRep,
          skipRest: words.skipRest,
        );
      },
      keepScreenOn: () => settings.load().keepScreenOn,
    );

/// The interface language, for text shown outside the widget tree.
AppLocalizations _words(SettingsRepository settings) {
  final chosen = settings.load().languageCode;
  return lookupAppLocalizations(
    basicLocaleListResolution([
      if (chosen != null) Locale(chosen),
      ...PlatformDispatcher.instance.locales,
    ], AppLocalizations.supportedLocales),
  );
}
