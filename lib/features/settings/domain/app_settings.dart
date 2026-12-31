enum AppThemeMode { system, light, dark }

final class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.languageCode,
    this.voicePackId,
    this.keepScreenOn = true,
    this.haptics = true,
    this.playAlongsideMusic = true,
  });

  final AppThemeMode themeMode;

  /// Interface language. Null follows the phone.
  final String? languageCode;

  /// Voice, chosen separately from the interface. Null means the first pack.
  final String? voicePackId;

  final bool keepScreenOn;

  /// Short vibrations at the moments that matter.
  final bool haptics;

  /// iOS only. An iPhone gives headset and lock-screen buttons to one app at a
  /// time, so the user picks: music keeps playing (lowered) and keeps the
  /// buttons, or music stops and the buttons control the workout.
  final bool playAlongsideMusic;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    String? Function()? languageCode,
    String? voicePackId,
    bool? keepScreenOn,
    bool? haptics,
    bool? playAlongsideMusic,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    languageCode: languageCode == null ? this.languageCode : languageCode(),
    voicePackId: voicePackId ?? this.voicePackId,
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    haptics: haptics ?? this.haptics,
    playAlongsideMusic: playAlongsideMusic ?? this.playAlongsideMusic,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.themeMode == themeMode &&
      other.languageCode == languageCode &&
      other.voicePackId == voicePackId &&
      other.keepScreenOn == keepScreenOn &&
      other.haptics == haptics &&
      other.playAlongsideMusic == playAlongsideMusic;

  @override
  int get hashCode => Object.hash(
    themeMode,
    languageCode,
    voicePackId,
    keepScreenOn,
    haptics,
    playAlongsideMusic,
  );
}
