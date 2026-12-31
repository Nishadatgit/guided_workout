import 'dart:async';
import 'dart:collection';
import 'dart:developer' as developer;

import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'voice_output.dart';

final class SoloudClipPlayer implements ClipPlayer {
  SoloudClipPlayer({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const _fade = Duration(milliseconds: 20);
  static const _toneLength = Duration(milliseconds: 90);

  /// Each load runs in its own isolate, so not all at once.
  static const _parallelLoads = 4;

  final AssetBundle _bundle;
  final _soloud = SoLoud.instance;
  final _sources = <String, AudioSource>{};
  AudioSource? _tone;
  SoundHandle? _playing;

  @override
  Future<Set<String>> open(Set<String> assets) async {
    if (!_soloud.isInitialized) {
      _sources.clear();
      // Null keeps the output running through silence, in place of a looping
      // silent sound: iOS suspends an app whose output stops, and starting it
      // again would make the next line late.
      _soloud.setAudioDeviceIdleTimeout(null);
      await _soloud.init(
        // A short mix block, because a clip starts on a block boundary.
        bufferSize: 1024,
        // Low latency would cost battery for minutes on end; what matters
        // here is that the delay is the same for every number.
        lowLatency: false,
      );
      _tone = await _soloud.loadWaveform(WaveForm.sin, false, 1, 0);
      _soloud.setWaveformFreq(_tone!, 880);
    }

    final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
    final bundled = manifest.listAssets().toSet();
    final waiting = Queue.of(
      assets.where((a) => bundled.contains(a) && !_sources.containsKey(a)),
    );
    Future<void> loadNext() async {
      while (waiting.isNotEmpty) {
        final asset = waiting.removeFirst();
        try {
          final data = await _bundle.load(asset);
          _sources[asset] = await _soloud.loadMem(
            asset,
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
        } on Object catch (error) {
          developer.log('Unplayable clip $asset', name: 'voice', error: error);
        }
      }
    }

    await Future.wait([for (var i = 0; i < _parallelLoads; i++) loadNext()]);
    return assets.where(_sources.containsKey).toSet();
  }

  @override
  Duration? play(String asset) {
    final source = _sources[asset];
    if (source == null) return null;
    try {
      _playing = _soloud.play(source);
      return _soloud.getLength(source);
    } on Object catch (error) {
      developer.log('Could not play $asset', name: 'voice', error: error);
      return null;
    }
  }

  @override
  Duration? playTone() {
    final tone = _tone;
    if (tone == null || !_soloud.isInitialized) return null;
    final handle = _playing = _soloud.play(tone, volume: 0.4, fadeIn: _fade);
    _soloud.scheduleStop(handle, _toneLength, fadeOut: _fade);
    return _toneLength;
  }

  @override
  void stop() {
    final handle = _playing;
    _playing = null;
    if (handle == null || !_soloud.isInitialized) return;
    unawaited(_soloud.stop(handle, fadeOut: _fade).catchError((_) {}));
  }

  @override
  Future<void> revive() async {
    if (!_soloud.isInitialized ||
        _soloud.getAudioDeviceState() == AudioDeviceState.started) {
      return;
    }
    try {
      await _soloud.startAudioDevice();
    } on SoLoudException {
      await _soloud.changeDevice();
    }
  }

  @override
  Future<void> close() async {
    _sources.clear();
    _tone = null;
    _playing = null;
    if (_soloud.isInitialized) await _soloud.deinitAsync();
  }
}
