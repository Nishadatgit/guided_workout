import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/workout/data/media_session_workout_host.dart';
import 'package:holdfast/features/workout/domain/workout_command.dart';
import 'package:holdfast/features/workout/domain/workout_host.dart';

WorkoutStatus _status({
  bool isPaused = false,
  bool canGoNext = false,
  bool canSkipRest = false,
}) => WorkoutStatus(
  title: 'Plank',
  detail: 'Set 1',
  isPaused: isPaused,
  canGoNext: canGoNext,
  canSkipRest: canSkipRest,
);

void main() {
  final counting = _status();
  final waiting = _status(canGoNext: true);
  final resting = _status(canSkipRest: true);
  final paused = _status(isPaused: true);

  test('one-button headsets', () {
    for (final status in [counting, waiting, resting, paused]) {
      expect(commandFor(HostButton.toggle, status), WorkoutCommand.primary);
    }
  });

  test('a definite pause or play', () {
    expect(commandFor(HostButton.pause, counting), WorkoutCommand.pause);
    expect(commandFor(HostButton.pause, waiting), WorkoutCommand.primary);
    expect(commandFor(HostButton.pause, paused), isNull);
    expect(commandFor(HostButton.play, paused), WorkoutCommand.resume);
    expect(commandFor(HostButton.play, waiting), WorkoutCommand.primary);
    expect(commandFor(HostButton.play, counting), isNull);
  });

  test('next, previous and stop', () {
    expect(commandFor(HostButton.next, resting), WorkoutCommand.skipRest);
    expect(commandFor(HostButton.next, waiting), WorkoutCommand.next);
    expect(commandFor(HostButton.previous, counting), WorkoutCommand.repeatRep);
    expect(commandFor(HostButton.stop, counting), WorkoutCommand.pause);
    expect(commandFor(HostButton.stop, paused), isNull);
  });

  group('session', () {
    late List<String> log;
    late List<WorkoutCommand> commands;
    late MediaSessionWorkoutHost host;

    setUp(() {
      log = [];
      commands = [];
      host = MediaSessionWorkoutHost(
        labels: () => const WorkoutHostLabels(
          pause: 'P',
          resume: 'R',
          next: 'N',
          skipRest: 'S',
        ),
        keepScreenOn: () => true,
        // Android does not answer once the app has been swiped away.
        holdServiceThroughPauses: (hold) {
          log.add('hold $hold');
          return Completer<void>().future;
        },
        setScreenOn: (on) async => log.add('screen $on'),
      );
      host.commands.listen(commands.add);
      host.buttons.playbackState
          .skip(1)
          .listen(
            (state) => log.add(
              '${state.processingState.name} ${state.playing} '
              '${state.controls.map((control) => control.label).join()}',
            ),
          );
    });

    test('ends on the change from playing that frees the wake lock', () async {
      await host.start(counting);
      host
        ..update(resting)
        ..update(resting)
        ..update(paused);
      await pumpEventQueue();
      await host.stop();
      await host.stop();
      host.update(counting);
      await pumpEventQueue();
      expect(log, [
        'screen true',
        'hold true',
        'ready true P',
        'ready true PS',
        'ready false R',
        'hold false',
        'screen false',
        'ready true P',
        'idle false ',
      ]);
    });

    test('buttons are ignored between workouts', () async {
      await host.buttons.click();
      await host.start(counting);
      await host.buttons.click(MediaButton.previous);
      await pumpEventQueue();
      expect(commands, [WorkoutCommand.repeatRep]);
    });

    test('swiping the app away ends the workout', () async {
      await host.start(counting);
      host.commands
          .where((command) => command == WorkoutCommand.confirmStop)
          .listen((_) => host.stop());
      await host.buttons.onTaskRemoved();
      expect(commands, [WorkoutCommand.stop, WorkoutCommand.confirmStop]);
      expect(
        host.buttons.playbackState.value.processingState,
        AudioProcessingState.idle,
      );
    });
  });
}
