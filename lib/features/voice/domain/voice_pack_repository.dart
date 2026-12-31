import 'voice_pack.dart';

abstract interface class VoicePackRepository {
  /// Every registered pack, in the order they are registered.
  Future<List<VoicePack>> all();
}
