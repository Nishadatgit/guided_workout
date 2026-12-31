// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get languageName => 'English';

  @override
  String get appTitle => 'Holdfast';

  @override
  String get exercisesTitle => 'Exercises';

  @override
  String get historyTitle => 'History';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get newExercise => 'New exercise';

  @override
  String get emptyExercisesTitle => 'Nothing to count yet';

  @override
  String get emptyExercisesBody =>
      'Add your first exercise, press start, and put the phone down.';

  @override
  String get exercisesLoadFailed => 'Your exercises could not be opened.';

  @override
  String get exercisesSaveFailed =>
      'That change could not be saved. Try again.';

  @override
  String startExercise(String name) {
    return 'Start $name';
  }

  @override
  String exerciseDeleted(String name) {
    return '$name deleted';
  }

  @override
  String get undo => 'Undo';

  @override
  String get tryAgain => 'Try again';

  @override
  String get loading => 'Loading';

  @override
  String holdSummary(int sets, int reps, int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets sets',
      one: '$sets set',
    );
    return '$_temp0 of $reps, $seconds s hold';
  }

  @override
  String tempoSummary(int sets, int reps, int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets sets',
      one: '$sets set',
    );
    return '$_temp0 of $reps, one rep every $seconds s';
  }

  @override
  String durationEstimate(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'About $minutes minutes with rests',
      one: 'About $minutes minute with rests',
    );
    return '$_temp0';
  }

  @override
  String get close => 'Close';

  @override
  String get nameHint => 'Name this exercise';

  @override
  String get nameLabel => 'Exercise name';

  @override
  String get nameMissing => 'Give it a name first';

  @override
  String get styleHold => 'Hold';

  @override
  String get styleTempo => 'Tempo';

  @override
  String get fieldSets => 'Sets';

  @override
  String get fieldReps => 'Reps in each set';

  @override
  String get fieldHold => 'Hold';

  @override
  String get fieldPace => 'One rep every';

  @override
  String get fieldGap => 'Gap between reps';

  @override
  String get fieldRest => 'Rest between sets';

  @override
  String get unitSeconds => 'seconds';

  @override
  String get advanceTitle => 'Next rep starts';

  @override
  String get advanceManual => 'When I say';

  @override
  String get advanceAuto => 'By itself';

  @override
  String stepLess(String field) {
    return 'Less: $field';
  }

  @override
  String stepMore(String field) {
    return 'More: $field';
  }

  @override
  String get typeValue => 'Type a number';

  @override
  String get saveExercise => 'Save exercise';

  @override
  String get deleteExercise => 'Delete exercise';

  @override
  String get discardTitle => 'Leave without saving?';

  @override
  String get discardBody => 'Your changes to this exercise will be lost.';

  @override
  String get discardConfirm => 'Discard changes';

  @override
  String get discardCancel => 'Keep editing';

  @override
  String get emptyHistoryTitle => 'No workouts yet';

  @override
  String get emptyHistoryBody => 'Finish a rep and the workout is kept here.';

  @override
  String get historyLoadFailed => 'Your history could not be opened.';

  @override
  String get historyDeleteFailed =>
      'That workout could not be deleted. Try again.';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String setCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets',
      one: '$count set',
    );
    return '$_temp0';
  }

  @override
  String repCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reps',
      one: '$count rep',
    );
    return '$_temp0';
  }

  @override
  String sessionComplete(String sets, String reps) {
    return '$sets, $reps';
  }

  @override
  String sessionPartial(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total reps',
      one: '$total rep',
    );
    return '$done of $_temp0, stopped early';
  }

  @override
  String get sessionDeleted => 'Workout deleted';

  @override
  String get deleteSession => 'Delete this workout';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'Phone';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get appLanguage => 'App language';

  @override
  String get appLanguageDetail => 'Buttons and labels';

  @override
  String get sameAsPhone => 'Same as phone';

  @override
  String get voice => 'Voice';

  @override
  String get voiceDetail =>
      'What the coach speaks. Set separately from the app language.';

  @override
  String get keepScreenOn => 'Keep screen on';

  @override
  String get keepScreenOnDetail =>
      'So you can glance at the count from the floor';

  @override
  String get vibration => 'Vibration';

  @override
  String get vibrationDetail =>
      'A short buzz when a hold starts, a hold ends or a set begins';

  @override
  String get playAlongsideMusic => 'Keep my music playing';

  @override
  String get playAlongsideMusicOn =>
      'Music gets quieter while the coach speaks, and keeps the headset and lock screen buttons.';

  @override
  String get playAlongsideMusicOff =>
      'Music stops, and the headset and lock screen buttons control the workout.';

  @override
  String get licences => 'Licences';

  @override
  String get stateGetReady => 'Get ready';

  @override
  String stateSet(int number) {
    return 'Set $number';
  }

  @override
  String stateRep(int number) {
    return 'Rep $number';
  }

  @override
  String get stateHold => 'Hold';

  @override
  String get stateRelax => 'Relax';

  @override
  String get stateReady => 'Ready?';

  @override
  String get stateTempo => 'Rep';

  @override
  String get stateRest => 'Rest';

  @override
  String get statePaused => 'Paused';

  @override
  String get tapAnywhere => 'Tap anywhere';

  @override
  String setProgress(String number, int total) {
    return 'Set $number of $total';
  }

  @override
  String repProgress(String number, int total) {
    return 'Rep $number of $total';
  }

  @override
  String workoutPosition(int set, int sets, int rep, int reps) {
    return 'Set $set of $sets, rep $rep of $reps';
  }

  @override
  String lockScreenDetail(String state, String position) {
    return '$state · $position';
  }

  @override
  String get startNextRep => 'Start the next rep';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get repeatRep => 'Repeat rep';

  @override
  String get nextRep => 'Next rep';

  @override
  String get skipRest => 'Skip rest';

  @override
  String get stopWorkout => 'Stop workout';

  @override
  String get pausedByOtherAudio => 'Paused for a call or another sound';

  @override
  String get pausedByOutputLost => 'Paused: headphones disconnected';

  @override
  String get stopQuestion => 'Stop this workout?';

  @override
  String stopKeeps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count reps you have done will be saved to your history.',
      one: 'The $count rep you have done will be saved to your history.',
    );
    return '$_temp0';
  }

  @override
  String get stopLosesNothing =>
      'No reps finished yet, so nothing will be saved.';

  @override
  String get keepGoing => 'Keep going';

  @override
  String get workoutComplete => 'Workout complete';

  @override
  String get stoppedEarly => 'Stopped early';

  @override
  String completeSummary(String sets, String reps, String name) {
    return '$sets, $reps of $name';
  }

  @override
  String partialSummary(int done, int total, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total reps',
      one: '$total rep',
    );
    return '$done of $_temp0 of $name';
  }

  @override
  String get done => 'Done';

  @override
  String get startFailedTitle => 'The workout could not start';

  @override
  String get startFailedBody =>
      'The phone would not open its speaker. Close other apps that are playing sound, then try again.';

  @override
  String get backToExercises => 'Back to exercises';
}
