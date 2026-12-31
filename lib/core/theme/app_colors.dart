import 'package:material_ui/material_ui.dart';

@immutable
final class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.ink,
    required this.inkSoft,
    required this.ground,
    required this.raise,
    required this.rule,
    required this.line,
    required this.go,
    required this.onGo,
    required this.focus,
    required this.selected,
    required this.done,
    required this.discard,
  });

  static const light = AppColors(
    ink: Color(0xFF12302B),
    inkSoft: Color(0xFF46605A),
    ground: Color(0xFFEAF0EE),
    raise: Color(0xFFFFFFFF),
    rule: Color(0xFFC6D3CF),
    line: Color(0xFFFFFFFF),
    go: Color(0xFFFF6A45),
    onGo: Color(0xFF12302B),
    focus: Color(0xFF0B6FA4),
    selected: Color(0xFFFFC629),
    done: Color(0xFF63C08B),
    discard: Color(0xFFFFD3C6),
  );

  static const dark = AppColors(
    ink: Color(0xFFF1F6F4),
    inkSoft: Color(0xFFA9BFB9),
    ground: Color(0xFF0F211E),
    raise: Color(0xFF193430),
    rule: Color(0xFF2F4C46),
    line: Color(0xFFF1F6F4),
    go: Color(0xFFFF7A57),
    onGo: Color(0xFF0F211E),
    focus: Color(0xFF74C8E6),
    selected: Color(0xFF8F6700),
    done: Color(0xFF1F7A50),
    discard: Color(0xFF3B1A12),
  );

  final Color ink;
  final Color inkSoft;
  final Color ground;
  final Color raise;
  final Color rule;
  final Color line;
  final Color go;
  final Color onGo;
  final Color focus;

  /// The current destination, and a stepper under the finger.
  final Color selected;

  /// Reps that were done, and switches that are on.
  final Color done;

  /// Behind a row being swiped away.
  final Color discard;

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  /// Only the two sets above exist, so there is nothing to vary.
  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      ink: mix(ink, other.ink),
      inkSoft: mix(inkSoft, other.inkSoft),
      ground: mix(ground, other.ground),
      raise: mix(raise, other.raise),
      rule: mix(rule, other.rule),
      line: mix(line, other.line),
      go: mix(go, other.go),
      onGo: mix(onGo, other.onGo),
      focus: mix(focus, other.focus),
      selected: mix(selected, other.selected),
      done: mix(done, other.done),
      discard: mix(discard, other.discard),
    );
  }
}
