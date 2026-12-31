import 'package:material_ui/material_ui.dart';

/// Four colours that blend into one field. Text has to stay legible on each.
typedef AmbientPalette = (Color, Color, Color, Color);

/// What the ambient field expresses.
enum AmbientMood {
  ready(
    from: Offset(.35, .9),
    light: (
      Color(0xFFFFE7A1),
      Color(0xFFFFD05A),
      Color(0xFFFFBD82),
      Color(0xFFFFF1CC),
    ),
    dark: (
      Color(0xFF3A2C08),
      Color(0xFF866005),
      Color(0xFF6E3A10),
      Color(0xFF22261A),
    ),
  ),
  hold(
    from: Offset(.18, .98),
    light: (
      Color(0xFFFF9D78),
      Color(0xFFFF7450),
      Color(0xFFFF8C93),
      Color(0xFFFFC47D),
    ),
    dark: (
      Color(0xFF6D2013),
      Color(0xFFB03A1D),
      Color(0xFF5E1732),
      Color(0xFF8A4414),
    ),
  ),
  wait(
    from: Offset(-.18, -.98),
    light: (
      Color(0xFFB4E2F3),
      Color(0xFF86CDEA),
      Color(0xFFA8C4F6),
      Color(0xFFA9E6DA),
    ),
    dark: (
      Color(0xFF0D3A52),
      Color(0xFF176C8A),
      Color(0xFF1D3A78),
      Color(0xFF0C5652),
    ),
  ),
  rest(
    from: Offset(.92, -.4),
    light: (
      Color(0xFFB3E4C4),
      Color(0xFF7FD0A0),
      Color(0xFF8EDCD0),
      Color(0xFFD8EDB0),
    ),
    dark: (
      Color(0xFF0E4030),
      Color(0xFF1C754D),
      Color(0xFF0B4A52),
      Color(0xFF3C6420),
    ),
  );

  const AmbientMood({
    required this.from,
    required this.light,
    required this.dark,
  });

  /// The way its colours wash in, with y pointing up: a hold rises, relaxing
  /// falls, a rest comes from the side.
  final Offset from;
  final AmbientPalette light;
  final AmbientPalette dark;
}

/// A mood on one of the two themes. Not part of the animated theme: its
/// in-between colours would each look like a change of their own.
@immutable
final class AmbientLook {
  const AmbientLook(this.mood, this.brightness);

  final AmbientMood mood;
  final Brightness brightness;

  bool get isLight => brightness == Brightness.light;
  AmbientPalette get palette => isLight ? mood.light : mood.dark;

  @override
  bool operator ==(Object other) =>
      other is AmbientLook &&
      other.mood == mood &&
      other.brightness == brightness;

  @override
  int get hashCode => Object.hash(mood, brightness);
}
