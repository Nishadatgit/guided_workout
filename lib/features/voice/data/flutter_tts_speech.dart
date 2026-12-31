import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'voice_output.dart';

final class FlutterTtsSpeech implements SpeechFallback {
  static const _longestLine = Duration(seconds: 8);
  static const _longestWarmUp = Duration(seconds: 3);

  final _tts = FlutterTts();

  /// The voice to use for each language asked for; null if there is none.
  final _voices = <String, String?>{};
  String? _voiceInUse;

  Completer<void>? _utterance;
  bool _hasStarted = false;
  bool _isWarmingUp = false;

  @override
  Future<void> open(Map<String, String> samples) async {
    _tts
      ..setStartHandler(() {
        _hasStarted = true;
        // Once it starts, the voice is loaded; no need to hear it out.
        if (_isWarmingUp) _end();
      })
      // An ending that arrives before this line has started belongs to the
      // line it cut off.
      ..setCompletionHandler(() {
        if (_hasStarted) _end();
      })
      ..setErrorHandler((_) => _end());
    // Otherwise the plugin deactivates the audio session after every line,
    // and with it goes the output that keeps the app alive on iOS. For the
    // same reason its setSharedInstance and setIosAudioCategory stay unused:
    // the session belongs to SystemVoiceSession.
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _tts.autoStopSharedSession(false);
    }
    _isWarmingUp = true;
    await _warmUp(samples).timeout(_longestWarmUp, onTimeout: () {});
    _isWarmingUp = false;
    stop();
    await _tts.setVolume(1);
  }

  Future<void> _warmUp(Map<String, String> samples) async {
    await _tts.setVolume(0);
    for (final MapEntry(key: language, value: text) in samples.entries) {
      await speak(text, language);
    }
  }

  @override
  Future<bool> speak(String text, String language) async {
    _end();
    final utterance = _utterance = Completer<void>();
    final voice = _voices.containsKey(language)
        ? _voices[language]
        : _voices[language] = await _findVoice(language);
    if (voice == null) return false;
    if (voice != _voiceInUse && !utterance.isCompleted) {
      await _tts.setLanguage(voice);
      _voiceInUse = voice;
    }
    // Cut off while the voice was being set up.
    if (utterance.isCompleted) return true;
    _hasStarted = false;
    await _tts.speak(text);
    await utterance.future.timeout(_longestLine, onTimeout: () {});
    return true;
  }

  @override
  void stop() {
    _end();
    unawaited(_tts.stop().catchError((_) => null));
  }

  void _end() {
    final utterance = _utterance;
    _utterance = null;
    if (utterance != null && !utterance.isCompleted) utterance.complete();
  }

  /// An `en-GB` voice is better than none for `en-US`.
  Future<String?> _findVoice(String language) async {
    for (final tag in {language, language.split('-').first}) {
      if (await _tts.isLanguageAvailable(tag) == true) return tag;
    }
    return null;
  }
}
