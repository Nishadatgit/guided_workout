/// The three platform pieces a [ClipCueSpeaker] speaks through, kept small so
/// that its decisions can be tested without a phone.
library;

enum VoiceSessionEvent {
  /// Something else needs the speaker to itself.
  interrupted,

  /// That something has finished.
  restored,

  /// Headphones were unplugged or disconnected.
  outputLost,

  /// Sound now goes somewhere else.
  outputChanged,
}

/// This app's place among the other apps that make sound.
abstract interface class VoiceSession {
  Future<void> open();

  /// Lowers other apps. False if the phone will not let this app speak now.
  /// Does nothing if they are lowered already.
  Future<bool> lowerOthers();

  Future<void> restoreOthers();

  Future<void> close();

  Stream<VoiceSessionEvent> get events;
}

/// Plays recordings with no perceptible delay.
abstract interface class ClipPlayer {
  /// Opens the output, keeps it open until [close], and loads those of
  /// [assets] that exist. Returns the ones that loaded.
  Future<Set<String>> open(Set<String> assets);

  /// Starts a clip and returns its length, or null if it cannot be played.
  Duration? play(String asset);

  /// Starts a short neutral tone, for when there are no words to be had.
  Duration? playTone();

  void stop();

  /// Gets a stopped output going again.
  Future<void> revive();

  Future<void> close();
}

/// The phone's built-in voice.
abstract interface class SpeechFallback {
  /// Gets the engine warm by silently speaking one of [samples], transcripts
  /// by language, so that the first real line is not late.
  Future<void> open(Map<String, String> samples);

  /// Completes when the words have been spoken or cut off. False if there is
  /// no voice for [language].
  Future<bool> speak(String text, String language);

  void stop();
}
