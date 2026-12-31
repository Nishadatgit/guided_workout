import 'dart:async';
import 'dart:developer' as developer;

import 'package:audio_service/audio_service.dart';
// Not exported by audio_service, which can only be configured once. See
// [_configure].
import 'package:audio_service_platform_interface/audio_service_platform_interface.dart'
    show AudioServiceConfigMessage, AudioServicePlatform, ConfigureRequest;
import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../domain/workout_command.dart';
import '../domain/workout_host.dart';

/// Names of the lock-screen buttons, for screen readers.
final class WorkoutHostLabels {
  const WorkoutHostLabels({
    required this.pause,
    required this.resume,
    required this.next,
    required this.skipRest,
  });

  final String pause;
  final String resume;
  final String next;
  final String skipRest;
}

/// Runs a workout as a media session: a foreground service with a wake lock on
/// Android, Now Playing on iOS.
final class MediaSessionWorkoutHost implements WorkoutHost {
  @visibleForTesting
  MediaSessionWorkoutHost({
    required this._labels,
    required this._keepScreenOn,
    required this._holdServiceThroughPauses,
    required this._setScreenOn,
  });

  /// Call once, from `main()`, before `runApp`. [labels] and [keepScreenOn]
  /// are read at the start of each workout, so changed settings apply.
  static Future<MediaSessionWorkoutHost> initialize({
    required String notificationChannelName,
    required WorkoutHostLabels Function() labels,
    required bool Function() keepScreenOn,
  }) async {
    final host = MediaSessionWorkoutHost(
      labels: labels,
      keepScreenOn: keepScreenOn,
      holdServiceThroughPauses: (hold) =>
          _configure(notificationChannelName, holdThroughPauses: hold),
      setScreenOn: (on) => WakelockPlus.toggle(enable: on),
    );
    await AudioService.init(
      builder: () => host.buttons,
      config: AudioServiceConfig(
        androidNotificationChannelId: _channelId,
        androidNotificationChannelName: notificationChannelName,
        androidNotificationIcon: _icon,
        androidResumeOnClick: false,
      ),
    );
    return host;
  }

  static const _channelId = 'dev.holdfast.workout';
  static const _icon = 'drawable/ic_notification';

  /// With `androidStopForegroundOnPause` on, audio_service drops the wake lock
  /// and the foreground service at every pause. With it off, it keeps both
  /// until the service is destroyed, which cannot happen while the app is
  /// open, so they would outlast the workout. Hence off during a workout, and
  /// on for its last moment.
  static Future<void> _configure(
    String channelName, {
    required bool holdThroughPauses,
  }) => AudioServicePlatform.instance.configure(
    ConfigureRequest(
      config: AudioServiceConfigMessage(
        androidNotificationChannelId: _channelId,
        androidNotificationChannelName: channelName,
        androidNotificationIcon: _icon,
        androidResumeOnClick: false,
        androidStopForegroundOnPause: !holdThroughPauses,
      ),
    ),
  );

  static const _longestGoodbye = Duration(seconds: 3);

  final WorkoutHostLabels Function() _labels;
  final bool Function() _keepScreenOn;
  final Future<void> Function(bool hold) _holdServiceThroughPauses;
  final Future<void> Function(bool on) _setScreenOn;

  final _commands = StreamController<WorkoutCommand>.broadcast();
  WorkoutStatus? _status;
  Completer<void>? _stopped;

  @visibleForTesting
  late final BaseAudioHandler buttons = _MediaButtons(_press, _onAppSwipedAway);

  @override
  Stream<WorkoutCommand> get commands => _commands.stream;

  @override
  Future<void> start(WorkoutStatus status) async {
    _stopped = Completer();
    _status = status;
    if (_keepScreenOn()) {
      await _attempt('keep the screen on', () => _setScreenOn(true));
    }
    _hold(true);
    // The service only starts, and takes its wake lock, on "playing".
    _show(status, isPlaying: true);
    if (status.isPaused) _show(status);
  }

  @override
  void update(WorkoutStatus status) {
    if (_status == null || _status == status) return;
    _status = status;
    _show(status);
  }

  @override
  Future<void> stop() async {
    final status = _status;
    if (status == null) return;
    _status = null;
    _hold(false);
    // The wake lock is only released on the way from playing to paused.
    if (status.isPaused) _show(status, isPlaying: true);
    buttons.playbackState.add(PlaybackState());
    await _attempt('let the screen turn off', () => _setScreenOn(false));
    _stopped?.complete();
  }

  /// Not awaited: it takes effect before any state sent after it, but once the
  /// app has been swiped away its answer never comes.
  void _hold(bool hold) => unawaited(
    _attempt('configure the service', () => _holdServiceThroughPauses(hold)),
  );

  void _show(WorkoutStatus status, {bool? isPlaying}) {
    final labels = _labels();
    final playing = isPlaying ?? !status.isPaused;
    buttons.mediaItem.add(
      MediaItem(id: 'workout', title: status.title, artist: status.detail),
    );
    buttons.playbackState.add(
      PlaybackState(
        processingState: AudioProcessingState.ready,
        playing: playing,
        controls: [
          playing
              ? _control(MediaControl.pause, labels.pause)
              : _control(MediaControl.play, labels.resume),
          if (status.canGoNext || status.canSkipRest)
            _control(
              MediaControl.skipToNext,
              status.canSkipRest ? labels.skipRest : labels.next,
            ),
        ],
        systemActions: {
          // iOS only delivers buttons that are declared. Android delivers them
          // all, and would show this one on the lock screen.
          if (defaultTargetPlatform == TargetPlatform.iOS)
            MediaAction.skipToPrevious,
        },
      ),
    );
  }

  static MediaControl _control(MediaControl control, String label) =>
      MediaControl(
        androidIcon: control.androidIcon,
        label: label,
        action: control.action,
      );

  void _press(HostButton button) {
    final status = _status;
    if (status == null) return;
    final command = commandFor(button, status);
    if (command != null) _commands.add(command);
  }

  Future<void> _onAppSwipedAway() async {
    if (_status == null) return;
    // Nobody is left to ask, so the question is answered as well. That lets
    // the app save the session and release the audio before the service, and
    // with it the whole app, goes away.
    _commands
      ..add(WorkoutCommand.stop)
      ..add(WorkoutCommand.confirmStop);
    await _stopped?.future.timeout(_longestGoodbye, onTimeout: stop);
  }

  Future<void> _attempt(String what, Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error, stackTrace) {
      developer.log(
        'Could not $what',
        name: 'workout_host',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}

@visibleForTesting
enum HostButton { toggle, play, pause, next, previous, stop }

/// What a media button asks of a workout in this state.
@visibleForTesting
WorkoutCommand? commandFor(HostButton button, WorkoutStatus status) =>
    switch (button) {
      HostButton.toggle => WorkoutCommand.primary,
      // Many Bluetooth headsets send a definite "pause" or "play" from their
      // one button. While a rep is waiting, that button means "next".
      HostButton.play || HostButton.pause
          when status.canGoNext && !status.isPaused =>
        WorkoutCommand.primary,
      HostButton.play => status.isPaused ? WorkoutCommand.resume : null,
      // Stopping takes a confirmation on the screen, so a headset's stop
      // button pauses.
      HostButton.pause ||
      HostButton.stop => status.isPaused ? null : WorkoutCommand.pause,
      HostButton.next =>
        status.canSkipRest ? WorkoutCommand.skipRest : WorkoutCommand.next,
      HostButton.previous => WorkoutCommand.repeatRep,
    };

final class _MediaButtons extends BaseAudioHandler {
  _MediaButtons(this._press, this._onAppSwipedAway);

  final void Function(HostButton) _press;
  final Future<void> Function() _onAppSwipedAway;

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async =>
      _press(switch (button) {
        MediaButton.media => HostButton.toggle,
        MediaButton.next => HostButton.next,
        MediaButton.previous => HostButton.previous,
      });

  @override
  Future<void> play() async => _press(HostButton.play);

  @override
  Future<void> pause() async => _press(HostButton.pause);

  @override
  Future<void> skipToNext() async => _press(HostButton.next);

  @override
  Future<void> skipToPrevious() async => _press(HostButton.previous);

  @override
  Future<void> stop() async => _press(HostButton.stop);

  @override
  Future<void> onTaskRemoved() => _onAppSwipedAway();

  /// Swiping the notification away does not end the workout.
  @override
  Future<void> onNotificationDeleted() async {}
}
