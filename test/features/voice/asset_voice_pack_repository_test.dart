import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/voice/data/asset_voice_pack_repository.dart';
import 'package:holdfast/features/workout/domain/engine/cue.dart';

final class _Bundle extends CachingAssetBundle {
  _Bundle(this._files);

  final Map<String, Object?> _files;

  @override
  Future<ByteData> load(String key) async {
    if (!_files.containsKey(key)) throw StateError('No asset $key');
    return ByteData.sublistView(utf8.encode(jsonEncode(_files[key])));
  }
}

AssetVoicePackRepository _repository(Map<String, Map<String, Object?>> packs) =>
    AssetVoicePackRepository(
      _Bundle({
        'assets/voice/index.json': {'packs': packs.keys.toList()},
        for (final MapEntry(:key, :value) in packs.entries)
          'assets/voice/$key/manifest.json': {
            'id': key,
            'language': key,
            'displayName': key,
            'lines': <String, Object?>{},
            ...value,
          },
      }),
    );

Map<String, Object?> _lines(Map<String, String> texts) => {
  for (final MapEntry(:key, :value) in texts.entries)
    key: [
      {'file': '$key.mp3', 'text': value},
    ],
};

void main() {
  test('keeps the registered order', () async {
    final packs = await _repository({'ml': {}, 'en': {}, 'fr': {}}).all();
    expect(packs.map((pack) => pack.id), ['ml', 'en', 'fr']);
  });

  test('borrows missing lines from a base listed after it', () async {
    final packs = await _repository({
      'ml': {
        'extends': 'en',
        'lines': _lines({'hold': 'pidikku'}),
      },
      'en': {
        'lines': _lines({'hold': 'Hold', 'count_1': 'one'}),
      },
    }).all();

    final hold = packs.first.clipsFor(const HoldStartCue()).single;
    expect(hold.transcript, 'pidikku');
    expect(hold.asset, 'assets/voice/ml/hold.mp3');
    final one = packs.first.clipsFor(const CountCue(1)).single;
    expect(one.asset, 'assets/voice/en/count_1.mp3');
    expect(one.language, 'en');
  });

  test('names the packs in a cycle', () {
    expect(
      _repository({
        'a': {'extends': 'b'},
        'b': {'extends': 'a'},
      }).all(),
      throwsA(
        isFormatException.having(
          (error) => error.message,
          'message',
          contains('a > b > a'),
        ),
      ),
    );
  });

  test('names a base that is not registered', () {
    expect(
      _repository({
        'ml': {'extends': 'en'},
      }).all(),
      throwsA(
        isFormatException.having(
          (error) => error.message,
          'message',
          allOf(contains('"ml"'), contains('"en"')),
        ),
      ),
    );
  });
}
