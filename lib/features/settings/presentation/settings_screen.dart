import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/display_text.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../l10n/app_localizations.dart';
import '../../voice/domain/voice_pack.dart';
import '../domain/app_settings.dart';
import 'choice_sheet.dart';
import 'settings_cubit.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.voicePacks,
    required this.padding,
  });

  final List<VoicePack> voicePacks;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<SettingsCubit>();
    final settings = context.watch<SettingsCubit>().state;

    final languages = {
      null: l10n.sameAsPhone,
      for (final locale in AppLocalizations.supportedLocales)
        locale.toLanguageTag(): lookupAppLocalizations(locale).languageName,
    };
    final voices = {for (final pack in voicePacks) pack.id: pack.displayName};
    final voice = voices.containsKey(settings.voicePackId)
        ? settings.voicePackId!
        : voices.keys.first;

    return ListView(
      padding: padding,
      children: [
        DisplayText(
          l10n.settingsTitle,
          style: Theme.of(context).textTheme.headlineLarge!,
        ),
        const SizedBox(height: 12),
        _Setting(
          title: l10n.appearance,
          below: SegmentedChoice(
            options: {
              AppThemeMode.system: l10n.themeSystem,
              AppThemeMode.light: l10n.themeLight,
              AppThemeMode.dark: l10n.themeDark,
            },
            selected: settings.themeMode,
            onSelected: (mode) =>
                cubit.change(settings.copyWith(themeMode: mode)),
          ),
        ),
        _PickOne(
          title: l10n.appLanguage,
          detail: l10n.appLanguageDetail,
          options: languages,
          selected: languages.containsKey(settings.languageCode)
              ? settings.languageCode
              : null,
          onSelected: (code) =>
              cubit.change(settings.copyWith(languageCode: () => code)),
        ),
        _PickOne(
          title: l10n.voice,
          detail: l10n.voiceDetail,
          options: voices,
          selected: voice,
          onSelected: (id) => cubit.change(settings.copyWith(voicePackId: id)),
        ),
        _Toggle(
          title: l10n.keepScreenOn,
          detail: l10n.keepScreenOnDetail,
          value: settings.keepScreenOn,
          onChanged: (isOn) =>
              cubit.change(settings.copyWith(keepScreenOn: isOn)),
        ),
        _Toggle(
          title: l10n.vibration,
          detail: l10n.vibrationDetail,
          value: settings.haptics,
          onChanged: (isOn) => cubit.change(settings.copyWith(haptics: isOn)),
        ),
        if (Theme.of(context).platform == TargetPlatform.iOS)
          _Toggle(
            title: l10n.playAlongsideMusic,
            detail: settings.playAlongsideMusic
                ? l10n.playAlongsideMusicOn
                : l10n.playAlongsideMusicOff,
            value: settings.playAlongsideMusic,
            onChanged: (isOn) =>
                cubit.change(settings.copyWith(playAlongsideMusic: isOn)),
          ),
        _Setting(
          title: l10n.licences,
          trailing: const AppIcon(AppGlyph.chevron, size: 20),
          onTap: () =>
              showLicensePage(context: context, applicationName: l10n.appTitle),
        ),
      ],
    );
  }
}

class _PickOne<T> extends StatelessWidget {
  const _PickOne({
    required this.title,
    required this.detail,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final String detail;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => _Setting(
    title: title,
    detail: detail,
    trailing: Text(
      options[selected]!,
      textAlign: TextAlign.end,
      style: Theme.of(context).textTheme.labelLarge!
          .copyWith(color: AppColors.of(context).inkSoft),
    ),
    onTap: () => showChoiceSheet(
      context,
      title: title,
      options: options,
      selected: selected,
      onSelected: onSelected,
    ),
  );
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => _Setting(
    title: title,
    detail: detail,
    trailing: Switch(value: value, onChanged: onChanged),
    onTap: () => onChanged(!value),
  );
}

class _Setting extends StatelessWidget {
  const _Setting({
    required this.title,
    this.detail,
    this.trailing,
    this.below,
    this.onTap,
  });

  final String title;
  final String? detail;
  final Widget? trailing;
  final Widget? below;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final row = Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.rule, width: 1.5)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    if (detail case final detail?)
                      Text(
                        detail,
                        style: text.bodySmall!.copyWith(color: colors.inkSoft),
                      ),
                  ],
                ),
              ),
              if (trailing case final trailing?) ...[
                const SizedBox(width: 16),
                if (trailing is Text)
                  Expanded(flex: 2, child: trailing)
                else
                  trailing,
              ],
            ],
          ),
          if (below case final below?) ...[const SizedBox(height: 12), below],
        ],
      ),
    );
    if (onTap == null) return row;
    return MergeSemantics(
      child: InkWell(onTap: onTap, child: row),
    );
  }
}
