import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_settings.dart';
import '../domain/settings_repository.dart';

final class PreferencesSettingsRepository implements SettingsRepository {
  const PreferencesSettingsRepository(this._preferences);

  static const _theme = 'theme';
  static const _language = 'language';
  static const _voice = 'voice';
  static const _screenOn = 'keep_screen_on';
  static const _haptics = 'haptics';
  static const _alongsideMusic = 'play_alongside_music';

  final SharedPreferencesWithCache _preferences;

  static Future<PreferencesSettingsRepository> open() async =>
      PreferencesSettingsRepository(
        await SharedPreferencesWithCache.create(
          cacheOptions: const SharedPreferencesWithCacheOptions(),
        ),
      );

  @override
  AppSettings load() {
    const defaults = AppSettings();
    return AppSettings(
      themeMode:
          AppThemeMode.values.asNameMap()[_preferences.getString(_theme)] ??
          defaults.themeMode,
      languageCode: _preferences.getString(_language),
      voicePackId: _preferences.getString(_voice),
      keepScreenOn: _preferences.getBool(_screenOn) ?? defaults.keepScreenOn,
      haptics: _preferences.getBool(_haptics) ?? defaults.haptics,
      playAlongsideMusic:
          _preferences.getBool(_alongsideMusic) ?? defaults.playAlongsideMusic,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _preferences.setString(_theme, settings.themeMode.name);
    await _setOrRemove(_language, settings.languageCode);
    await _setOrRemove(_voice, settings.voicePackId);
    await _preferences.setBool(_screenOn, settings.keepScreenOn);
    await _preferences.setBool(_haptics, settings.haptics);
    await _preferences.setBool(_alongsideMusic, settings.playAlongsideMusic);
  }

  Future<void> _setOrRemove(String key, String? value) => value == null
      ? _preferences.remove(key)
      : _preferences.setString(key, value);
}
