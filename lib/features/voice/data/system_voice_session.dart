// AudioDeviceType is marked experimental, but it is the only way audio_session
// tells headphones from the phone's own speaker.
// ignore_for_file: experimental_member_use

import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

import 'voice_output.dart';

/// Android audio focus and the iOS audio session.
final class SystemVoiceSession implements VoiceSession {
  SystemVoiceSession({required bool playAlongsideMusic})
    : _mixes = playAlongsideMusic;

  static const _mixing = AVAudioSessionCategoryOptions.mixWithOthers;

  /// Unplugging is reported twice, once by each of two system signals.
  static const _sameUnplugging = Duration(seconds: 3);

  final bool _mixes;
  final bool _isAndroid = defaultTargetPlatform == TargetPlatform.android;
  final _events = StreamController<VoiceSessionEvent>.broadcast();
  final _subscriptions = <StreamSubscription<void>>[];
  final _sinceOutputLost = Stopwatch();

  late AudioSession _session;
  Future<void> _lastChange = Future.value();
  bool _isLowered = false;
  bool _isInterrupted = false;

  @override
  Stream<VoiceSessionEvent> get events => _events.stream;

  @override
  Future<void> open() => _inOrder(() async {
    _session = await AudioSession.instance;
    await _session.configure(
      AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playback,
        // Without mixing, iOS stops the music and makes this the Now Playing
        // app, which is the only way to receive headset and lock-screen
        // buttons.
        avAudioSessionCategoryOptions: _mixes
            ? _mixing
            : AVAudioSessionCategoryOptions.none,
        avAudioSessionMode: AVAudioSessionMode.defaultMode,
        androidAudioAttributes: const AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType:
            AndroidAudioFocusGainType.gainTransientMayDuck,
      ),
    );
    _isLowered = false;
    _isInterrupted = false;
    if (!_isAndroid) await _session.setActive(true);
    if (_subscriptions.isEmpty) {
      _subscriptions
        ..add(_session.interruptionEventStream.listen(_onInterruption))
        ..add(_session.becomingNoisyEventStream.listen((_) => _outputLost()))
        ..add(_session.devicesChangedEventStream.listen(_onDevicesChanged));
    }
  });

  @override
  Future<bool> lowerOthers() => _inOrder(() async {
    if (_isLowered && !_isInterrupted) return true;
    final isAllowed = _isAndroid ? await _takeFocus() : await _duckOnIos();
    if (isAllowed) {
      _isLowered = true;
      _isInterrupted = false;
    }
    return isAllowed;
  });

  @override
  Future<void> restoreOthers() => _inOrder(() async {
    if (!_isLowered) return;
    _isLowered = false;
    if (_isAndroid) {
      await _session.setActive(false);
    } else if (_mixes && !_isInterrupted) {
      await _setIosOptions(_mixing);
    }
  });

  @override
  Future<void> close() => _inOrder(() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _isLowered = false;
    await _session.setActive(
      false,
      avAudioSessionSetActiveOptions:
          AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation,
    );
  });

  Future<bool> _takeFocus() async {
    // An app may hold a call without the kind of focus that refuses ours.
    if (await _isInCall()) return false;
    if (await _session.setActive(true)) return true;
    // audio_session remembers a refused request as if it had been granted,
    // and would answer yes the next time without asking.
    await _session.setActive(false);
    return false;
  }

  Future<bool> _isInCall() async {
    final mode = await AndroidAudioManager().getMode();
    return mode == AndroidAudioHardwareMode.ringtone ||
        mode == AndroidAudioHardwareMode.inCall ||
        mode == AndroidAudioHardwareMode.inCommunication;
  }

  Future<bool> _duckOnIos() async {
    try {
      if (_isInterrupted) await _session.setActive(true);
      if (_mixes) {
        await _setIosOptions(
          _mixing | AVAudioSessionCategoryOptions.duckOthers,
        );
      }
      return true;
    } on Object {
      return false;
    }
  }

  /// NEEDS A REAL IPHONE. Apple documents ducking as lasting until the session
  /// is deactivated, but deactivating between lines would stop the silent
  /// output and let iOS suspend the app. So the option is switched while the
  /// session stays active. If a device shows that this does not restore the
  /// music, it stays low until the workout ends, and nothing else breaks.
  Future<void> _setIosOptions(AVAudioSessionCategoryOptions options) async {
    await AVAudioSession().setCategory(
      AVAudioSessionCategory.playback,
      options,
      AVAudioSessionMode.defaultMode,
    );
    await _session.setActive(true);
  }

  Future<void> _onInterruption(AudioInterruptionEvent event) async {
    final losesFocus =
        _isAndroid && event.begin && event.type != AudioInterruptionType.duck;
    final meaning = meaningOf(
      event,
      isAndroid: _isAndroid,
      isInCall:
          losesFocus &&
          event.type == AudioInterruptionType.unknown &&
          await _isInCall(),
    );
    if (losesFocus) {
      // Give it up, so that the next line asks again.
      unawaited(
        _inOrder(() async {
          _isLowered = false;
          await _session.setActive(false);
        }),
      );
    }
    if (meaning == null) return;
    if (meaning == VoiceSessionEvent.interrupted) _isInterrupted = true;
    _events.add(meaning);
  }

  void _onDevicesChanged(AudioDevicesChangedEvent event) {
    if (event.devicesRemoved.any((device) => isPersonalOutput(device.type))) {
      _outputLost();
    } else {
      _events.add(VoiceSessionEvent.outputChanged);
    }
  }

  void _outputLost() {
    if (_sinceOutputLost.isRunning &&
        _sinceOutputLost.elapsed < _sameUnplugging) {
      return;
    }
    _sinceOutputLost
      ..reset()
      ..start();
    _events.add(VoiceSessionEvent.outputLost);
  }

  Future<T> _inOrder<T>(Future<T> Function() change) {
    final result = _lastChange.then((_) => change());
    _lastChange = result.then((_) {}, onError: (_) {});
    return result;
  }
}

/// What an interruption means for a workout, or null if it can carry on.
@visibleForTesting
VoiceSessionEvent? meaningOf(
  AudioInterruptionEvent event, {
  required bool isAndroid,
  required bool isInCall,
}) {
  if (!event.begin) return VoiceSessionEvent.restored;
  return switch (event.type) {
    // A navigation prompt.
    AudioInterruptionType.duck => null,
    AudioInterruptionType.pause => VoiceSessionEvent.interrupted,
    // On Android, focus lost for good: the user started some music, which the
    // next line will lower. On iOS, every interruption arrives this way.
    AudioInterruptionType.unknown =>
      isAndroid && !isInCall ? null : VoiceSessionEvent.interrupted,
  };
}

/// Outputs whose loss would send the coach's voice into the room. Android's
/// own signal for this only works while a line is being spoken, so the device
/// list covers the silences.
@visibleForTesting
bool isPersonalOutput(AudioDeviceType type) => switch (type) {
  AudioDeviceType.wiredHeadphones ||
  AudioDeviceType.wiredHeadset ||
  AudioDeviceType.bluetoothA2dp ||
  AudioDeviceType.bluetoothLe ||
  AudioDeviceType.usbAudio ||
  AudioDeviceType.hearingAid => true,
  _ => false,
};
