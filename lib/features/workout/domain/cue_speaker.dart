import 'engine/coaching_rules.dart';
import 'engine/cue.dart';

/// Why the outside world wants the workout to go quiet.
enum AudioInterruption {
  /// A phone call, alarm or another app that needs the speaker to itself.
  otherAudio,

  /// Headphones were unplugged or disconnected.
  outputLost,
}

/// Gives cues a voice.
abstract interface class CueSpeaker {
  /// Loads everything [cues] need, and keeps the audio output open until
  /// [release] so that nothing is late and the app survives a locked screen.
  /// Returns the pacing that suits the chosen voice.
  Future<CoachingRules> prepare(Set<Cue> cues);

  /// Speaks at once, cutting off anything still being said. Never throws: a
  /// cue that cannot be voiced is skipped, and the workout goes on.
  void speak(Cue cue);

  /// Cuts off the current line.
  void silence();

  Stream<AudioInterruption> get interruptions;

  /// Lets the current line finish, then closes the output and restores other
  /// apps' volume.
  Future<void> release();
}
