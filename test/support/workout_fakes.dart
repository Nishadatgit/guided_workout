import 'dart:async';

import 'package:holdfast/features/history/domain/history_repository.dart';
import 'package:holdfast/features/history/domain/session_record.dart';
import 'package:holdfast/features/workout/domain/cue_speaker.dart';
import 'package:holdfast/features/workout/domain/engine/coaching_rules.dart';
import 'package:holdfast/features/workout/domain/engine/cue.dart';
import 'package:holdfast/features/workout/domain/workout_command.dart';
import 'package:holdfast/features/workout/domain/workout_host.dart';

import 'engine_harness.dart';

final class FakeSpeaker implements CueSpeaker {
  final spoken = <Cue>[];
  final events = <String>[];
  final interruptionsController = StreamController<AudioInterruption>.broadcast(
    sync: true,
  );

  /// Completes the preparation when set; otherwise it is over at once.
  Completer<void>? preparation;
  bool isBroken = false;

  @override
  Future<CoachingRules> prepare(Set<Cue> cues) async {
    await preparation?.future;
    if (isBroken) throw StateError('no audio');
    return const CoachingRules(timings: testTimings);
  }

  @override
  void speak(Cue cue) => spoken.add(cue);
  @override
  void silence() => events.add('silence');
  @override
  Stream<AudioInterruption> get interruptions => interruptionsController.stream;
  @override
  Future<void> release() async => events.add('release');
}

final class FakeHost implements WorkoutHost {
  final events = <String>[];
  WorkoutStatus? status;
  final controller = StreamController<WorkoutCommand>.broadcast(sync: true);

  @override
  Future<void> start(WorkoutStatus status) async => events.add('start');
  @override
  void update(WorkoutStatus status) => this.status = status;
  @override
  Future<void> stop() async => events.add('stop');
  @override
  Stream<WorkoutCommand> get commands => controller.stream;
}

final class FakeHistory implements HistoryRepository {
  final records = <SessionRecord>[];
  int _nextId = 1;

  @override
  Future<void> add(SessionRecord record) async => records.add(
    SessionRecord(
      id: _nextId++,
      exerciseName: record.exerciseName,
      finishedAt: record.finishedAt,
      sets: record.sets,
      repsPerSet: record.repsPerSet,
      completedReps: record.completedReps,
    ),
  );
  @override
  Future<List<SessionRecord>> all() async =>
      [...records]..sort((a, b) => b.finishedAt.compareTo(a.finishedAt));
  @override
  Future<void> delete(int id) async =>
      records.removeWhere((record) => record.id == id);
}
