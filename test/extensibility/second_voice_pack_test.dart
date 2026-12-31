import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/voice/data/asset_voice_pack_repository.dart';
import 'package:holdfast/features/voice/domain/voice_pack.dart';
import 'package:holdfast/features/workout/domain/engine/cue.dart';
import 'package:holdfast/features/workout/domain/engine/workout_engine.dart';
import 'package:holdfast/features/workout/domain/engine/workout_plan.dart';
import 'package:holdfast/features/workout/domain/engine/workout_snapshot.dart';

import '../support/engine_harness.dart';

/// A pack for a made-up language that brings its own coaching and pacing and
/// borrows English numbers. This is all a new voice should ever need.
const _dummyPack = {
  'id': 'dummy',
  'extends': 'en',
  'language': 'xx',
  'displayName': 'Dummy',
  'holdCounting': {'countAllUpTo': 5, 'thenEvery': 10, 'countdownLast': 2},
  'timingsMs': {'repIntro': 2500},
  'lines': {
    'hold': [
      {'file': 'hold.ogg', 'text': 'zad'},
    ],
    'relax': [
      {'file': 'relax.ogg', 'text': 'luft'},
      {'file': 'relax_v2.ogg', 'text': 'luft mo'},
    ],
  },
};

/// The app's real assets, plus the new pack and its line in the index.
final class _BundleWithDummyPack extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final text = switch (key) {
      'assets/voice/index.json' => jsonEncode({
        'packs': ['en', 'dummy'],
      }),
      'assets/voice/dummy/manifest.json' => jsonEncode(_dummyPack),
      _ => File(key).readAsStringSync(),
    };
    return ByteData.sublistView(utf8.encode(text));
  }
}

void main() {
  late VoicePack english;
  late VoicePack dummy;

  setUpAll(() async {
    [english, dummy] = await AssetVoicePackRepository(_BundleWithDummyPack())
        .all();
  });

  test('a new pack speaks its own lines and borrows the rest', () {
    final hold = dummy.clipsFor(const HoldStartCue()).single;
    expect(hold.transcript, 'zad');
    expect(hold.language, 'xx');
    expect(hold.asset, 'assets/voice/dummy/hold.ogg');

    final seven = dummy.clipsFor(const CountCue(7)).single;
    expect(seven.transcript, 'Seven');
    expect(seven.language, english.language);
    expect(seven.asset, 'assets/voice/en/count_7.ogg');
  });

  test('the same engine follows the new pack', () {
    const plan = WorkoutPlan(
      sets: 1,
      reps: 1,
      restSeconds: 0,
      style: HoldStyle(seconds: 15),
    );
    final h = EngineHarness(plan, rules: dummy.rules);
    h
      ..run(h.engine.start)
      ..runTo(WorkoutPhase.complete);

    expect(h.cues.whereType<CountCue>().map((c) => c.number), [
      1, 2, 3, 4, 5, 10, 2, 1, //
    ]);
    expect(
      h.dueAt(const HoldStartCue()) - h.dueAt(const RepStartCue(1)),
      const Duration(milliseconds: 2500),
    );
    final rotation = ClipRotation();
    expect(
      [for (var i = 0; i < 3; i++) rotation.pick(dummy, const RelaxCue())]
          .map((clip) => clip!.transcript),
      ['luft', 'luft mo', 'luft'],
    );
  });

  test('every pack has words for everything the engine can say', () {
    const rests = 30;
    final longest = [
      const WorkoutPlan(
        sets: WorkoutLimits.maxSets,
        reps: WorkoutLimits.maxReps,
        restSeconds: rests,
        style: TempoStyle(paceSeconds: 1),
      ),
      for (var s = 1; s <= WorkoutLimits.maxHoldSeconds; s++)
        WorkoutPlan(
          sets: 2,
          reps: s == 1 ? WorkoutLimits.maxReps : 1,
          restSeconds: rests,
          style: HoldStyle(seconds: s, autoAdvanceGapSeconds: 2),
        ),
    ];
    for (final pack in [english, dummy]) {
      final spoken = <Cue>{const PausedCue(), const ResumedCue()};
      for (final plan in longest) {
        final clock = ManualClock();
        final engine = WorkoutEngine(
          plan: plan,
          clock: clock,
          rules: pack.rules,
        );
        spoken.addAll(engine.start().map((e) => e.cue));
        while (engine.nextDeadline != null) {
          clock.now = engine.nextDeadline!;
          spoken.addAll(engine.advance().map((e) => e.cue));
        }
      }
      expect(
        spoken.where((cue) => pack.clipsFor(cue).isEmpty),
        isEmpty,
        reason: pack.id,
      );
    }
  });
}
