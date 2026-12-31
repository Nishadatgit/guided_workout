import '../../workout/domain/engine/coaching_rules.dart';
import '../../workout/domain/engine/cue.dart';
import 'cue_line_id.dart';

/// One recording of a line, and the words to fall back on if it is missing.
final class VoiceClip {
  const VoiceClip({
    required this.asset,
    required this.transcript,
    required this.language,
  });

  /// Full asset path.
  final String asset;
  final String transcript;

  /// BCP 47 tag, for the built-in voice.
  final String language;
}

/// A voice: which clips speak each cue, and how it paces a workout.
final class VoicePack {
  VoicePack({
    required this.id,
    required this.language,
    required this.displayName,
    required this.rules,
    required this._lines,
  });

  /// Reads a manifest stored at [folder]. With [base], lines this pack leaves
  /// out are taken from there, so a pack can bring its own coaching and keep
  /// another pack's numbers.
  factory VoicePack.fromManifest(
    Map<String, Object?> json, {
    required String folder,
    VoicePack? base,
  }) {
    final language = json['language']! as String;
    final lines = {...?base?._lines};
    (json['lines']! as Map<String, Object?>).forEach((lineId, variants) {
      lines[lineId] = [
        for (final variant
            in (variants! as List<Object?>).cast<Map<String, Object?>>())
          VoiceClip(
            asset: '$folder/${variant['file']}',
            transcript: variant['text']! as String,
            language: language,
          ),
      ];
    });
    return VoicePack(
      id: json['id']! as String,
      language: language,
      displayName: json['displayName']! as String,
      rules: _rulesFrom(json, base?.rules ?? const CoachingRules()),
      lines: lines,
    );
  }

  /// The pack a manifest borrows missing lines from, if any.
  static String? baseIdOf(Map<String, Object?> json) =>
      json['extends'] as String?;

  final String id;
  final String language;

  /// Shown in settings, in the pack's own language.
  final String displayName;
  final CoachingRules rules;
  final Map<String, List<VoiceClip>> _lines;

  /// Every variant that can speak [cue]. Empty if the pack has none.
  List<VoiceClip> clipsFor(Cue cue) => _lines[lineIdFor(cue)] ?? const [];

  static CoachingRules _rulesFrom(
    Map<String, Object?> json,
    CoachingRules base,
  ) {
    final counting = json['holdCounting'] as Map<String, Object?>? ?? const {};
    final timings = json['timingsMs'] as Map<String, Object?>? ?? const {};
    Duration time(String key, Duration fallback) => switch (timings[key]) {
      final int value => Duration(milliseconds: value),
      _ => fallback,
    };
    return CoachingRules(
      holdCounting: HoldCountPolicy(
        countAllUpTo:
            counting['countAllUpTo'] as int? ?? base.holdCounting.countAllUpTo,
        thenEvery: counting['thenEvery'] as int? ?? base.holdCounting.thenEvery,
        countdownLast:
            counting['countdownLast'] as int? ??
            base.holdCounting.countdownLast,
      ),
      timings: CueTimings(
        getReady: time('getReady', base.timings.getReady),
        setIntro: time('setIntro', base.timings.setIntro),
        repIntro: time('repIntro', base.timings.repIntro),
        holdTail: time('holdTail', base.timings.holdTail),
        relax: time('relax', base.timings.relax),
        resumeLead: time('resumeLead', base.timings.resumeLead),
      ),
    );
  }
}

/// Takes a line's variants in turn, so the coach does not repeat itself.
final class ClipRotation {
  final _next = <String, int>{};

  VoiceClip? pick(VoicePack pack, Cue cue) {
    final clips = pack.clipsFor(cue);
    if (clips.isEmpty) return null;
    final lineId = lineIdFor(cue);
    final index = _next[lineId] ?? 0;
    _next[lineId] = index + 1;
    return clips[index % clips.length];
  }
}
