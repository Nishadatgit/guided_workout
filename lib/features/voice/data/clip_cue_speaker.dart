import 'dart:async';
import 'dart:developer' as developer;

import '../../workout/domain/cue_speaker.dart';
import '../../workout/domain/engine/coaching_rules.dart';
import '../../workout/domain/engine/cue.dart';
import '../domain/voice_pack.dart';
import 'flutter_tts_speech.dart';
import 'soloud_clip_player.dart';
import 'system_voice_session.dart';
import 'voice_output.dart';

/// Speaks cues with a voice pack's recordings, and with the phone's own voice
/// where a recording is missing.
final class ClipCueSpeaker implements CueSpeaker {
  ClipCueSpeaker({
    required this._pack,
    required this._session,
    required this._clips,
    required this._speech,
  });

  /// The speaker for a real phone. [playAlongsideMusic] only matters on iOS;
  /// see `AppSettings.playAlongsideMusic`.
  factory ClipCueSpeaker.system({
    required VoicePack pack,
    required bool playAlongsideMusic,
  }) => ClipCueSpeaker(
    pack: pack,
    session: SystemVoiceSession(playAlongsideMusic: playAlongsideMusic),
    clips: SoloudClipPlayer(),
    speech: FlutterTtsSpeech(),
  );

  /// Longer than the gap between two counted seconds, so that music stays low
  /// through a count instead of pumping.
  static const restoreDelay = Duration(milliseconds: 1200);

  static const _longestLine = Duration(seconds: 8);

  final VoicePack _pack;
  final VoiceSession _session;
  final ClipPlayer _clips;
  final SpeechFallback _speech;

  final _rotation = ClipRotation();
  final _interruptions = StreamController<AudioInterruption>.broadcast();
  StreamSubscription<VoiceSessionEvent>? _events;

  Future<void> _lastTransition = Future.value();
  bool _isOpen = false;

  /// The phone refused to let us speak, or took the speaker away. Until it
  /// gives it back, lines ask first instead of starting at once.
  bool _isRefused = false;

  _Line? _line;
  Timer? _restore;

  @override
  Stream<AudioInterruption> get interruptions => _interruptions.stream;

  @override
  Future<CoachingRules> prepare(Set<Cue> cues) => _inOrder(() async {
    _events ??= _session.events.listen(_onSessionEvent);
    _isRefused = false;
    await _attempt('open the audio session', _session.open);

    final needed = {for (final cue in cues) ..._pack.clipsFor(cue)};
    var loaded = const <String>{};
    await _attempt('load clips', () async {
      loaded = await _clips.open({for (final clip in needed) clip.asset});
    });
    final samples = {
      for (final clip in needed)
        if (!loaded.contains(clip.asset)) clip.language: clip.transcript,
    };
    if (samples.isNotEmpty) {
      await _attempt('open text-to-speech', () => _speech.open(samples));
    }
    _isOpen = true;
    return _pack.rules;
  });

  @override
  void speak(Cue cue) {
    if (!_isOpen) return;
    final clip = _rotation.pick(_pack, cue);
    if (clip == null) return;
    _cut();
    _restore?.cancel();
    final line = _line = _Line();
    unawaited(
      _attempt('speak $cue', () => _say(line, clip)).then((_) {
        // A line that failed part-way must not hold the music down.
        if (!line.isPlaying) _finish(line);
      }),
    );
  }

  @override
  void silence() {
    if (_line == null) return;
    _cut();
    _scheduleRestore();
  }

  @override
  Future<void> release() => _inOrder(() async {
    if (!_isOpen) return;
    await _line?.done.timeout(_longestLine, onTimeout: () {});
    _isOpen = false;
    _cut();
    _restore?.cancel();
    unawaited(_events?.cancel());
    _events = null;
    // The output goes first: iOS will not deactivate a session in use.
    await _attempt('close the output', _clips.close);
    await _attempt('close the audio session', _session.close);
  });

  Future<void> _say(_Line line, VoiceClip clip) async {
    final permission = _askToSpeak();
    if (_isRefused) {
      if (!await permission) return;
      _isRefused = false;
      await _clips.revive();
      if (line.isOver) return;
    }
    // Normally there is no waiting for permission: the count has to land on
    // the second, and it is almost always given.
    final spoken = _attempt('speak', () => _start(line, clip));
    if (!await permission) {
      if (identical(_line, line)) _cut();
      _refuse();
    }
    await spoken;
  }

  /// If even asking fails, speaking over the music beats silence.
  Future<bool> _askToSpeak() async {
    var isAllowed = true;
    await _attempt('lower other apps', () async {
      isAllowed = await _session.lowerOthers();
    });
    return isAllowed;
  }

  Future<void> _start(_Line line, VoiceClip clip) async {
    if (_playFor(line, _clips.play(clip.asset))) return;
    line.isSpeech = true;
    final hasVoice = await _speech.speak(clip.transcript, clip.language);
    if (hasVoice || line.isOver) return;
    line.isSpeech = false;
    _playFor(line, _clips.playTone());
  }

  bool _playFor(_Line line, Duration? length) {
    if (length == null) return false;
    line.ending = Timer(length, () => _finish(line));
    return true;
  }

  void _finish(_Line line) {
    if (!identical(_line, line)) return;
    line.end();
    _line = null;
    _scheduleRestore();
  }

  void _cut() {
    final line = _line;
    if (line == null) return;
    _line = null;
    line.isSpeech ? _speech.stop() : _clips.stop();
    line.end();
  }

  void _scheduleRestore() {
    _restore?.cancel();
    if (!_isOpen) return;
    _restore = Timer(
      restoreDelay,
      () => _attempt('restore other apps', _session.restoreOthers),
    );
  }

  void _onSessionEvent(VoiceSessionEvent event) {
    switch (event) {
      case VoiceSessionEvent.interrupted:
        _cut();
        _refuse();
      case VoiceSessionEvent.outputLost:
        _interruptions.add(AudioInterruption.outputLost);
        _attempt('revive the output', _clips.revive);
      case VoiceSessionEvent.restored || VoiceSessionEvent.outputChanged:
        _attempt('revive the output', _clips.revive);
    }
  }

  void _refuse() {
    if (_isRefused) return;
    _isRefused = true;
    _interruptions.add(AudioInterruption.otherAudio);
  }

  /// Keeps a release that is still waiting for the last line from closing an
  /// output that the next workout has just opened.
  Future<T> _inOrder<T>(Future<T> Function() transition) {
    final result = _lastTransition.then((_) => transition());
    _lastTransition = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Audio trouble must never end a workout.
  Future<void> _attempt(String what, Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error, stackTrace) {
      developer.log(
        'Could not $what',
        name: 'voice',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}

final class _Line {
  final _done = Completer<void>();
  Timer? ending;
  bool isSpeech = false;

  bool get isPlaying => ending?.isActive ?? false;
  bool get isOver => _done.isCompleted;
  Future<void> get done => _done.future;

  void end() {
    ending?.cancel();
    if (!_done.isCompleted) _done.complete();
  }
}
