import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/voice_pack.dart';
import '../domain/voice_pack_repository.dart';

/// Reads the voice packs bundled with the app. A pack is registered by listing
/// its folder in `assets/voice/index.json`.
final class AssetVoicePackRepository implements VoicePackRepository {
  AssetVoicePackRepository(this._bundle);

  static const _root = 'assets/voice';

  final AssetBundle _bundle;

  @override
  Future<List<VoicePack>> all() async {
    final index = await _readJson('$_root/index.json');
    final ids = (index['packs']! as List<Object?>).cast<String>();
    final manifests = Map.fromIterables(
      ids,
      await Future.wait([
        for (final id in ids) _readJson('$_root/$id/manifest.json'),
      ]),
    );
    final packs = <String, VoicePack>{};

    VoicePack resolve(String id, List<String> path) {
      final ready = packs[id];
      if (ready != null) return ready;
      if (path.contains(id)) {
        throw FormatException(
          'Voice packs extend each other in a circle: '
          '${[...path, id].join(' > ')}',
        );
      }
      final manifest = manifests[id];
      if (manifest == null) {
        throw FormatException(
          'Voice pack "${path.last}" extends "$id", which is not listed in '
          '$_root/index.json',
        );
      }
      final baseId = VoicePack.baseIdOf(manifest);
      return packs[id] = VoicePack.fromManifest(
        manifest,
        folder: '$_root/$id',
        base: baseId == null ? null : resolve(baseId, [...path, id]),
      );
    }

    return [for (final id in ids) resolve(id, const [])];
  }

  Future<Map<String, Object?>> _readJson(String asset) async =>
      jsonDecode(await _bundle.loadString(asset, cache: false))
          as Map<String, Object?>;
}
