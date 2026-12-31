import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// The app's one ease: quick to answer, slow to settle.
const appEase = Cubic(.16, 1, .3, 1);

/// Archivo at any point on its weight and width axes. [tracking] is in em.
///
/// The plain weight is set as well, for scripts Archivo lacks: those fall back
/// to a system font that may not have the axes.
TextStyle archivo(
  double size, {
  int weight = 500,
  double width = 100,
  double height = 1.25,
  double tracking = 0,
  Color? color,
  bool tabular = false,
}) => TextStyle(
  fontFamily: 'Archivo',
  fontSize: size,
  fontWeight: FontWeight(weight),
  fontVariations: [
    FontVariation('wght', weight.toDouble()),
    FontVariation('wdth', width),
  ],
  fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  height: height,
  letterSpacing: tracking * size,
  color: color,
);

ThemeData appTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final c = isLight ? AppColors.light : AppColors.dark;
  final scheme = ColorScheme.fromSeed(seedColor: c.go, brightness: brightness)
      .copyWith(
        primary: c.ink,
        onPrimary: c.ground,
        secondary: c.go,
        onSecondary: c.onGo,
        secondaryContainer: c.selected,
        onSecondaryContainer: c.ink,
        surface: c.ground,
        onSurface: c.ink,
        onSurfaceVariant: c.inkSoft,
        surfaceContainerLow: c.raise,
        surfaceContainer: c.raise,
        surfaceContainerHigh: c.raise,
        surfaceContainerHighest: c.raise,
        surfaceTint: Colors.transparent,
        outline: c.inkSoft,
        outlineVariant: c.rule,
        inverseSurface: c.ink,
        onInverseSurface: c.ground,
        inversePrimary: c.ground,
      );
  final text = TextTheme(
    headlineLarge: archivo(
      34,
      weight: 800,
      width: 112,
      height: 1.1,
      tracking: -.02,
    ),
    headlineMedium: archivo(32, weight: 850, height: 1.08, tracking: -.02),
    headlineSmall: archivo(26, weight: 800, height: 1.15),
    titleLarge: archivo(20, weight: 750, height: 1.2, tracking: -.01),
    titleMedium: archivo(17, weight: 700),
    titleSmall: archivo(15, weight: 700),
    bodyLarge: archivo(17),
    bodyMedium: archivo(15, height: 1.35),
    bodySmall: archivo(14.5, height: 1.35),
    labelLarge: archivo(16, weight: 700),
    labelMedium: archivo(14, weight: 700),
    labelSmall: archivo(12.5, weight: 600),
  ).apply(bodyColor: c.ink, displayColor: c.ink);

  Color navColor(Set<WidgetState> states) =>
      states.contains(WidgetState.selected) ? c.ink : c.inkSoft;

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Archivo',
    textTheme: text,
    scaffoldBackgroundColor: c.ground,
    focusColor: c.focus.withValues(alpha: .28),
    dividerTheme: DividerThemeData(color: c.rule, thickness: 1.5, space: 1.5),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.go,
      selectionColor: c.go.withValues(alpha: .4),
      selectionHandleColor: c.go,
    ),
    appBarTheme: AppBarThemeData(
      systemOverlayStyle: systemBars(brightness),
      titleTextStyle: text.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: c.raise,
      indicatorColor: c.selected,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: navColor(states)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => archivo(
          12.5,
          weight: states.contains(WidgetState.selected) ? 750 : 600,
          color: navColor(states),
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.raise,
      indicatorColor: c.selected,
      selectedIconTheme: IconThemeData(color: c.ink),
      unselectedIconTheme: IconThemeData(color: c.inkSoft),
      selectedLabelTextStyle: archivo(12.5, weight: 750, color: c.ink),
      unselectedLabelTextStyle: archivo(12.5, weight: 600, color: c.inkSoft),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.ink,
      foregroundColor: c.ground,
      extendedSizeConstraints: const BoxConstraints(minHeight: 60),
      extendedPadding: const EdgeInsetsDirectional.only(start: 18, end: 24),
      shape: const StadiumBorder(),
      extendedTextStyle: archivo(17, weight: 700),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: archivo(16, weight: 600, color: c.ground),
      actionTextColor: c.ground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(c.line),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? c.done : c.rule,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? c.done : c.inkSoft,
      ),
      thumbIcon: const WidgetStatePropertyAll(null),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.raise,
      titleTextStyle: text.headlineSmall,
      contentTextStyle: text.bodyLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.raise,
      modalBarrierColor: scrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
    extensions: [c],
  );
}

const scrim = Color(0x8C061411);

/// Bars that let the app show through, with icons that stay legible.
SystemUiOverlayStyle systemBars(Brightness background) {
  final icons = background == Brightness.light
      ? Brightness.dark
      : Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: background,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
  );
}
