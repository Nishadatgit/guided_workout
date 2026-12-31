// ignore_for_file: experimental_member_use

import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holdfast/features/voice/data/system_voice_session.dart';
import 'package:holdfast/features/voice/data/voice_output.dart';

void main() {
  VoiceSessionEvent? begin(
    AudioInterruptionType type, {
    bool isAndroid = true,
    bool isInCall = false,
  }) => meaningOf(
    AudioInterruptionEvent(true, type),
    isAndroid: isAndroid,
    isInCall: isInCall,
  );

  test('a navigation prompt does not stop a workout', () {
    expect(begin(AudioInterruptionType.duck), isNull);
  });

  test('neither does music the user starts on Android', () {
    expect(begin(AudioInterruptionType.unknown), isNull);
  });

  test('calls do, however they are announced', () {
    const interrupted = VoiceSessionEvent.interrupted;
    expect(begin(AudioInterruptionType.pause), interrupted);
    expect(begin(AudioInterruptionType.unknown, isInCall: true), interrupted);
    expect(begin(AudioInterruptionType.unknown, isAndroid: false), interrupted);
  });

  test('only personal outputs count as lost', () {
    expect(isPersonalOutput(AudioDeviceType.bluetoothA2dp), isTrue);
    expect(isPersonalOutput(AudioDeviceType.wiredHeadphones), isTrue);
    expect(isPersonalOutput(AudioDeviceType.builtInSpeaker), isFalse);
    expect(isPersonalOutput(AudioDeviceType.telephony), isFalse);
  });
}
