import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/voice/data/clip_cue_speaker.dart';
import 'package:holdfast/features/voice/data/voice_output.dart';
import 'package:holdfast/features/voice/domain/voice_pack.dart';
import 'package:holdfast/features/workout/domain/cue_speaker.dart';
import 'package:holdfast/features/workout/domain/engine/cue.dart';

const _clipLength = Duration(milliseconds: 600);

final class _Phone implements VoiceSession, ClipPlayer {
  _Phone(this.log);

  final List<String> log;
  final signals = StreamController<VoiceSessionEvent>.broadcast(sync: true);
  Set<String> recorded = {};
  bool isBroken = false;
  bool allowsSpeech = true;
  bool isLowered = false;
  bool isClosed = false;

  @override
  Stream<VoiceSessionEvent> get events => signals.stream;

  @override
  Future<Set<String>> open([Set<String> assets = const {}]) async {
    if (isBroken) throw StateError('no audio');
    isClosed = false;
    return assets.intersection(recorded);
  }

  @override
  Future<bool> lowerOthers() async {
    if (isBroken) throw StateError('no focus');
    return isLowered = allowsSpeech;
  }

  @override
  Future<void> restoreOthers() async => isLowered = false;

  @override
  Duration? play(String asset) {
    if (isBroken) throw StateError('no output');
    if (!recorded.contains(asset)) return null;
    log.add('play $asset');
    return _clipLength;
  }

  @override
  Duration? playTone() {
    log.add('tone');
    return const Duration(milliseconds: 90);
  }

  @override
  void stop() => log.add('stop clip');

  @override
  Future<void> revive() async => log.add('revive');

  @override
  Future<void> close() async {
    isClosed = true;
    isLowered = false;
  }
}

final class _Voice implements SpeechFallback {
  _Voice(this.log);

  final List<String> log;
  Map<String, String>? samples;
  bool hasVoice = true;
  Completer<bool>? _speaking;

  @override
  Future<void> open(Map<String, String> samples) async =>
      this.samples = samples;

  @override
  Future<bool> speak(String text, String language) {
    if (!hasVoice) return Future.value(false);
    log.add('say $language $text');
    return (_speaking = Completer()).future;
  }

  void finish() => _speaking?.complete(true);

  @override
  void stop() {
    log.add('stop speech');
    finish();
  }
}

void main() {
  late List<String> log;
  late _Phone phone;
  late _Voice voice;
  late ClipCueSpeaker speaker;
  late List<AudioInterruption> interruptions;

  final pack = VoicePack.fromManifest({
    'id': 'en',
    'language': 'en-US',
    'displayName': 'English',
    'lines': {
      for (var n = 1; n <= 9; n++)
        'count_$n': [
          {'file': '$n', 'text': 'number $n'},
        ],
      'encourage': [
        {'file': 'good', 'text': 'Good'},
        {'file': 'nice', 'text': 'Nice'},
      ],
      'workout_complete': [
        {'file': 'done', 'text': 'Workout complete'},
      ],
    },
  }, folder: 'v');

  final cues = {
    for (var n = 1; n <= 9; n++) CountCue(n),
    const EncourageCue(),
    const WorkoutCompleteCue(),
  };

  setUp(() {
    log = [];
    phone = _Phone(log)
      ..recorded = {
        for (final cue in cues)
          for (final clip in pack.clipsFor(cue)) clip.asset,
      };
    voice = _Voice(log);
  });

  // Inside fake time, or its futures would complete in real time.
  void createSpeaker() {
    speaker = ClipCueSpeaker(
      pack: pack,
      session: phone,
      clips: phone,
      speech: voice,
    );
    interruptions = [];
    speaker.interruptions.listen(interruptions.add);
  }

  void prepared(void Function(FakeAsync async) body) => fakeAsync((async) {
    createSpeaker();
    speaker.prepare(cues);
    async.flushMicrotasks();
    body(async);
  });

  test('a missing clip is spoken by the phone from its transcript', () {
    phone.recorded.remove('v/2');
    prepared((async) {
      expect(voice.samples, {'en-US': 'number 2'});
      speaker
        ..speak(const CountCue(1))
        ..speak(const CountCue(2));
      async.flushMicrotasks();
      expect(log, ['play v/1', 'stop clip', 'say en-US number 2']);
    });
  });

  test('text-to-speech stays closed when every clip exists', () {
    prepared((_) => expect(voice.samples, isNull));
  });

  test('without a clip or a voice, a tone still marks the moment', () {
    phone.recorded.clear();
    voice.hasVoice = false;
    prepared((async) {
      speaker.speak(const CountCue(1));
      async.flushMicrotasks();
      expect(log, ['tone']);
    });
  });

  test('takes variants in turn', () {
    prepared((async) {
      for (var i = 0; i < 3; i++) {
        speaker.speak(const EncourageCue());
        async.elapse(const Duration(seconds: 3));
      }
      expect(log, ['play v/good', 'play v/nice', 'play v/good']);
    });
  });

  test('a new line starts at once and cuts off the last', () {
    phone.recorded.remove('v/1');
    prepared((async) {
      speaker.speak(const CountCue(1));
      async.flushMicrotasks();
      speaker.speak(const CountCue(2));
      expect(log, ['say en-US number 1', 'stop speech', 'play v/2']);
      speaker.silence();
      expect(log.last, 'stop clip');
    });
  });

  test('music stays low through a count and comes back after it', () {
    prepared((async) {
      for (var n = 1; n <= 9; n++) {
        speaker.speak(CountCue(n));
        for (var i = 0; i < 10; i++) {
          async.elapse(const Duration(milliseconds: 100));
          expect(phone.isLowered, isTrue);
        }
      }
      async.elapse(_clipLength + ClipCueSpeaker.restoreDelay);
      expect(phone.isLowered, isFalse);
    });
  });

  test('music stays low until a spoken line has really ended', () {
    phone.recorded.clear();
    prepared((async) {
      speaker.speak(const CountCue(1));
      async.elapse(const Duration(seconds: 3));
      expect(phone.isLowered, isTrue);
      voice.finish();
      async.elapse(ClipCueSpeaker.restoreDelay);
      expect(phone.isLowered, isFalse);
    });
  });

  test('passes on interruptions and lost headphones', () {
    prepared((async) {
      phone.signals.add(VoiceSessionEvent.outputChanged);
      phone.signals.add(VoiceSessionEvent.outputLost);
      phone.signals.add(VoiceSessionEvent.interrupted);
      async.flushMicrotasks();
      expect(interruptions, [
        AudioInterruption.outputLost,
        AudioInterruption.otherAudio,
      ]);
    });
  });

  test('a call in progress silences the line and is reported once', () {
    phone.allowsSpeech = false;
    prepared((async) {
      speaker.speak(const CountCue(1));
      async.flushMicrotasks();
      expect(log, ['play v/1', 'stop clip']);
      log.clear();
      speaker.speak(const CountCue(2));
      async.flushMicrotasks();
      expect(log, isEmpty);
      expect(interruptions, [AudioInterruption.otherAudio]);
    });
  });

  test('speaks again, on a revived output, once the call is over', () {
    prepared((async) {
      phone.signals.add(VoiceSessionEvent.interrupted);
      speaker.speak(const CountCue(3));
      async.flushMicrotasks();
      expect(log, ['revive', 'play v/3']);
    });
  });

  test('never throws, and gives the pacing even without audio', () {
    phone.isBroken = true;
    fakeAsync((async) {
      createSpeaker();
      Object? rules;
      speaker.prepare(cues).then((value) => rules = value);
      async.flushMicrotasks();
      expect(rules, pack.rules);
      speaker.speak(const CountCue(1));
      async.elapse(const Duration(seconds: 5));
    });
  });

  test('release lets the last line finish', () {
    prepared((async) {
      speaker.speak(const WorkoutCompleteCue());
      var released = false;
      speaker.release().then((_) => released = true);
      async.elapse(_clipLength - const Duration(milliseconds: 1));
      expect(phone.isClosed, isFalse);
      async.elapse(const Duration(milliseconds: 1));
      expect(released, isTrue);
      expect(phone.isClosed, isTrue);
      expect(phone.isLowered, isFalse);
      expect(log, ['play v/done']);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('can be released twice and prepared again', () {
    prepared((async) {
      speaker
        ..release()
        ..release();
      async.flushMicrotasks();
      speaker.speak(const CountCue(1));
      expect(log, isEmpty);
      speaker.prepare(cues);
      async.flushMicrotasks();
      speaker.speak(const CountCue(1));
      expect(log, ['play v/1']);
    });
  });

  test('an unvoiced cue is skipped', () {
    prepared((async) {
      speaker.speak(const RelaxCue());
      async.flushMicrotasks();
      expect(log, isEmpty);
    });
  });
}
