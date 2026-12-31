import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../core/haptics/haptics.dart';
import '../core/theme/app_theme.dart';
import '../features/exercises/presentation/exercises_cubit.dart';
import '../features/history/presentation/history_cubit.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/presentation/settings_cubit.dart';
import '../features/workout/presentation/ambient_field.dart';
import '../l10n/app_localizations.dart';
import 'app_dependencies.dart';
import 'home_shell.dart';

class HoldfastApp extends StatefulWidget {
  const HoldfastApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<HoldfastApp> createState() => _HoldfastAppState();
}

class _HoldfastAppState extends State<HoldfastApp> {
  @override
  void initState() {
    super.initState();
    LicenseRegistry.addLicense(_fontLicence);
    // Ahead of time, so the first workout opens on the real thing.
    unawaited(AmbientProgram.load());
  }

  static Stream<LicenseEntry> _fontLicence() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Archivo',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  }

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => SettingsCubit(widget.dependencies.settings)),
      BlocProvider(
        create: (_) => ExercisesCubit(widget.dependencies.exercises)..load(),
      ),
      BlocProvider(
        create: (_) => HistoryCubit(widget.dependencies.history)..load(),
      ),
      RepositoryProvider(
        create: (context) {
          final settings = context.read<SettingsCubit>();
          return Haptics(isEnabled: () => settings.state.haptics);
        },
      ),
    ],
    child: BlocBuilder<SettingsCubit, AppSettings>(
      buildWhen: (before, after) =>
          before.themeMode != after.themeMode ||
          before.languageCode != after.languageCode,
      builder: (context, settings) => MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        themeMode: switch (settings.themeMode) {
          AppThemeMode.system => ThemeMode.system,
          AppThemeMode.light => ThemeMode.light,
          AppThemeMode.dark => ThemeMode.dark,
        },
        locale: _localeFor(settings.languageCode),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemBars(Theme.of(context).brightness),
          child: child!,
        ),
        home: HomeShell(dependencies: widget.dependencies),
      ),
    ),
  );

  /// Null, meaning the phone's, also for a language this version dropped.
  static Locale? _localeFor(String? code) => AppLocalizations.supportedLocales
      .where((locale) => locale.toLanguageTag() == code)
      .firstOrNull;
}
