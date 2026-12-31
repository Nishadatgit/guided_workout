import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// This language's own name, shown in the language picker.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageName;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Holdfast'**
  String get appTitle;

  /// No description provided for @exercisesTitle.
  ///
  /// In en, this message translates to:
  /// **'Exercises'**
  String get exercisesTitle;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @newExercise.
  ///
  /// In en, this message translates to:
  /// **'New exercise'**
  String get newExercise;

  /// No description provided for @emptyExercisesTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to count yet'**
  String get emptyExercisesTitle;

  /// No description provided for @emptyExercisesBody.
  ///
  /// In en, this message translates to:
  /// **'Add your first exercise, press start, and put the phone down.'**
  String get emptyExercisesBody;

  /// No description provided for @exercisesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Your exercises could not be opened.'**
  String get exercisesLoadFailed;

  /// No description provided for @exercisesSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'That change could not be saved. Try again.'**
  String get exercisesSaveFailed;

  /// Read by screen readers for the round start button.
  ///
  /// In en, this message translates to:
  /// **'Start {name}'**
  String startExercise(String name);

  /// No description provided for @exerciseDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted'**
  String exerciseDeleted(String name);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// Read by screen readers while a list loads.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// One line describing an exercise of timed holds, e.g. '2 sets of 3, 10 s hold'.
  ///
  /// In en, this message translates to:
  /// **'{sets, plural, one{{sets} set} other{{sets} sets}} of {reps}, {seconds} s hold'**
  String holdSummary(int sets, int reps, int seconds);

  /// One line describing a paced exercise, e.g. '3 sets of 8, one rep every 3 s'.
  ///
  /// In en, this message translates to:
  /// **'{sets, plural, one{{sets} set} other{{sets} sets}} of {reps}, one rep every {seconds} s'**
  String tempoSummary(int sets, int reps, int seconds);

  /// No description provided for @durationEstimate.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, one{About {minutes} minute with rests} other{About {minutes} minutes with rests}}'**
  String durationEstimate(int minutes);

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @nameHint.
  ///
  /// In en, this message translates to:
  /// **'Name this exercise'**
  String get nameHint;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Exercise name'**
  String get nameLabel;

  /// No description provided for @nameMissing.
  ///
  /// In en, this message translates to:
  /// **'Give it a name first'**
  String get nameMissing;

  /// Kind of rep: hold a position for a time.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get styleHold;

  /// Kind of rep: move at a steady pace.
  ///
  /// In en, this message translates to:
  /// **'Tempo'**
  String get styleTempo;

  /// No description provided for @fieldSets.
  ///
  /// In en, this message translates to:
  /// **'Sets'**
  String get fieldSets;

  /// No description provided for @fieldReps.
  ///
  /// In en, this message translates to:
  /// **'Reps in each set'**
  String get fieldReps;

  /// No description provided for @fieldHold.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get fieldHold;

  /// No description provided for @fieldPace.
  ///
  /// In en, this message translates to:
  /// **'One rep every'**
  String get fieldPace;

  /// No description provided for @fieldGap.
  ///
  /// In en, this message translates to:
  /// **'Gap between reps'**
  String get fieldGap;

  /// No description provided for @fieldRest.
  ///
  /// In en, this message translates to:
  /// **'Rest between sets'**
  String get fieldRest;

  /// No description provided for @unitSeconds.
  ///
  /// In en, this message translates to:
  /// **'seconds'**
  String get unitSeconds;

  /// Heading over two choices: advanceManual and advanceAuto.
  ///
  /// In en, this message translates to:
  /// **'Next rep starts'**
  String get advanceTitle;

  /// No description provided for @advanceManual.
  ///
  /// In en, this message translates to:
  /// **'When I say'**
  String get advanceManual;

  /// No description provided for @advanceAuto.
  ///
  /// In en, this message translates to:
  /// **'By itself'**
  String get advanceAuto;

  /// Read by screen readers for the minus button of a number field.
  ///
  /// In en, this message translates to:
  /// **'Less: {field}'**
  String stepLess(String field);

  /// Read by screen readers for the plus button of a number field.
  ///
  /// In en, this message translates to:
  /// **'More: {field}'**
  String stepMore(String field);

  /// Read by screen readers: what tapping the number does.
  ///
  /// In en, this message translates to:
  /// **'Type a number'**
  String get typeValue;

  /// No description provided for @saveExercise.
  ///
  /// In en, this message translates to:
  /// **'Save exercise'**
  String get saveExercise;

  /// No description provided for @deleteExercise.
  ///
  /// In en, this message translates to:
  /// **'Delete exercise'**
  String get deleteExercise;

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave without saving?'**
  String get discardTitle;

  /// No description provided for @discardBody.
  ///
  /// In en, this message translates to:
  /// **'Your changes to this exercise will be lost.'**
  String get discardBody;

  /// No description provided for @discardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get discardConfirm;

  /// No description provided for @discardCancel.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get discardCancel;

  /// No description provided for @emptyHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'No workouts yet'**
  String get emptyHistoryTitle;

  /// No description provided for @emptyHistoryBody.
  ///
  /// In en, this message translates to:
  /// **'Finish a rep and the workout is kept here.'**
  String get emptyHistoryBody;

  /// No description provided for @historyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Your history could not be opened.'**
  String get historyLoadFailed;

  /// No description provided for @historyDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'That workout could not be deleted. Try again.'**
  String get historyDeleteFailed;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @setCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} set} other{{count} sets}}'**
  String setCount(int count);

  /// No description provided for @repCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} rep} other{{count} reps}}'**
  String repCount(int count);

  /// A finished workout in the history, e.g. '3 sets, 6 reps'. Built from setCount and repCount.
  ///
  /// In en, this message translates to:
  /// **'{sets}, {reps}'**
  String sessionComplete(String sets, String reps);

  /// No description provided for @sessionPartial.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total, plural, one{{total} rep} other{{total} reps}}, stopped early'**
  String sessionPartial(int done, int total);

  /// No description provided for @sessionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Workout deleted'**
  String get sessionDeleted;

  /// No description provided for @deleteSession.
  ///
  /// In en, this message translates to:
  /// **'Delete this workout'**
  String get deleteSession;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// Follow the phone's light or dark setting. Keep it short: it shares a row with themeLight and themeDark.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguage;

  /// No description provided for @appLanguageDetail.
  ///
  /// In en, this message translates to:
  /// **'Buttons and labels'**
  String get appLanguageDetail;

  /// No description provided for @sameAsPhone.
  ///
  /// In en, this message translates to:
  /// **'Same as phone'**
  String get sameAsPhone;

  /// No description provided for @voice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get voice;

  /// No description provided for @voiceDetail.
  ///
  /// In en, this message translates to:
  /// **'What the coach speaks. Set separately from the app language.'**
  String get voiceDetail;

  /// No description provided for @keepScreenOn.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on'**
  String get keepScreenOn;

  /// No description provided for @keepScreenOnDetail.
  ///
  /// In en, this message translates to:
  /// **'So you can glance at the count from the floor'**
  String get keepScreenOnDetail;

  /// No description provided for @vibration.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get vibration;

  /// No description provided for @vibrationDetail.
  ///
  /// In en, this message translates to:
  /// **'A short buzz when a hold starts, a hold ends or a set begins'**
  String get vibrationDetail;

  /// No description provided for @playAlongsideMusic.
  ///
  /// In en, this message translates to:
  /// **'Keep my music playing'**
  String get playAlongsideMusic;

  /// iPhone only. Shown while the switch is on. An iPhone gives those buttons to one app at a time.
  ///
  /// In en, this message translates to:
  /// **'Music gets quieter while the coach speaks, and keeps the headset and lock screen buttons.'**
  String get playAlongsideMusicOn;

  /// iPhone only. Shown while the switch is off.
  ///
  /// In en, this message translates to:
  /// **'Music stops, and the headset and lock screen buttons control the workout.'**
  String get playAlongsideMusicOff;

  /// No description provided for @licences.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get licences;

  /// State words fill the width of the workout screen and are read from two metres. Shorter is bigger.
  ///
  /// In en, this message translates to:
  /// **'Get ready'**
  String get stateGetReady;

  /// Announces the set about to begin.
  ///
  /// In en, this message translates to:
  /// **'Set {number}'**
  String stateSet(int number);

  /// Announces the rep about to begin.
  ///
  /// In en, this message translates to:
  /// **'Rep {number}'**
  String stateRep(int number);

  /// No description provided for @stateHold.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get stateHold;

  /// No description provided for @stateRelax.
  ///
  /// In en, this message translates to:
  /// **'Relax'**
  String get stateRelax;

  /// The coach waits for the user to start the next rep.
  ///
  /// In en, this message translates to:
  /// **'Ready?'**
  String get stateReady;

  /// Shown above the huge number of the current rep.
  ///
  /// In en, this message translates to:
  /// **'Rep'**
  String get stateTempo;

  /// No description provided for @stateRest.
  ///
  /// In en, this message translates to:
  /// **'Rest'**
  String get stateRest;

  /// No description provided for @statePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statePaused;

  /// No description provided for @tapAnywhere.
  ///
  /// In en, this message translates to:
  /// **'Tap anywhere'**
  String get tapAnywhere;

  /// {number} is drawn much larger than the words around it.
  ///
  /// In en, this message translates to:
  /// **'Set {number} of {total}'**
  String setProgress(String number, int total);

  /// {number} is drawn much larger than the words around it.
  ///
  /// In en, this message translates to:
  /// **'Rep {number} of {total}'**
  String repProgress(String number, int total);

  /// Lock screen, and read by screen readers.
  ///
  /// In en, this message translates to:
  /// **'Set {set} of {sets}, rep {rep} of {reps}'**
  String workoutPosition(int set, int sets, int rep, int reps);

  /// e.g. 'Hold · Set 1 of 2, rep 2 of 3'.
  ///
  /// In en, this message translates to:
  /// **'{state} · {position}'**
  String lockScreenDetail(String state, String position);

  /// No description provided for @startNextRep.
  ///
  /// In en, this message translates to:
  /// **'Start the next rep'**
  String get startNextRep;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @repeatRep.
  ///
  /// In en, this message translates to:
  /// **'Repeat rep'**
  String get repeatRep;

  /// No description provided for @nextRep.
  ///
  /// In en, this message translates to:
  /// **'Next rep'**
  String get nextRep;

  /// No description provided for @skipRest.
  ///
  /// In en, this message translates to:
  /// **'Skip rest'**
  String get skipRest;

  /// No description provided for @stopWorkout.
  ///
  /// In en, this message translates to:
  /// **'Stop workout'**
  String get stopWorkout;

  /// No description provided for @pausedByOtherAudio.
  ///
  /// In en, this message translates to:
  /// **'Paused for a call or another sound'**
  String get pausedByOtherAudio;

  /// No description provided for @pausedByOutputLost.
  ///
  /// In en, this message translates to:
  /// **'Paused: headphones disconnected'**
  String get pausedByOutputLost;

  /// No description provided for @stopQuestion.
  ///
  /// In en, this message translates to:
  /// **'Stop this workout?'**
  String get stopQuestion;

  /// No description provided for @stopKeeps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{The {count} rep you have done will be saved to your history.} other{The {count} reps you have done will be saved to your history.}}'**
  String stopKeeps(int count);

  /// No description provided for @stopLosesNothing.
  ///
  /// In en, this message translates to:
  /// **'No reps finished yet, so nothing will be saved.'**
  String get stopLosesNothing;

  /// No description provided for @keepGoing.
  ///
  /// In en, this message translates to:
  /// **'Keep going'**
  String get keepGoing;

  /// No description provided for @workoutComplete.
  ///
  /// In en, this message translates to:
  /// **'Workout complete'**
  String get workoutComplete;

  /// No description provided for @stoppedEarly.
  ///
  /// In en, this message translates to:
  /// **'Stopped early'**
  String get stoppedEarly;

  /// e.g. '3 sets, 6 reps of Side plank'. Built from setCount and repCount.
  ///
  /// In en, this message translates to:
  /// **'{sets}, {reps} of {name}'**
  String completeSummary(String sets, String reps, String name);

  /// No description provided for @partialSummary.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total, plural, one{{total} rep} other{{total} reps}} of {name}'**
  String partialSummary(int done, int total, String name);

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @startFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'The workout could not start'**
  String get startFailedTitle;

  /// No description provided for @startFailedBody.
  ///
  /// In en, this message translates to:
  /// **'The phone would not open its speaker. Close other apps that are playing sound, then try again.'**
  String get startFailedBody;

  /// No description provided for @backToExercises.
  ///
  /// In en, this message translates to:
  /// **'Back to exercises'**
  String get backToExercises;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
