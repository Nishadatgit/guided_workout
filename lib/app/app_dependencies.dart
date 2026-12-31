import '../features/exercises/domain/exercise_repository.dart';
import '../features/history/domain/history_repository.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/domain/settings_repository.dart';
import '../features/voice/domain/voice_pack.dart';
import '../features/workout/domain/cue_speaker.dart';
import '../features/workout/domain/workout_host.dart';

/// Everything the screens need from outside, built once in `main`.
final class AppDependencies {
  const AppDependencies({
    required this.exercises,
    required this.history,
    required this.settings,
    required this.voicePacks,
    required this.createSpeaker,
    required this.createHost,
  });

  final ExerciseRepository exercises;
  final HistoryRepository history;
  final SettingsRepository settings;

  /// Never empty. The first is the default.
  final List<VoicePack> voicePacks;

  /// Made per workout, so a changed setting applies to the next one.
  final CueSpeaker Function(VoicePack pack, AppSettings settings) createSpeaker;
  final WorkoutHost Function(AppSettings settings) createHost;
}
