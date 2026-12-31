import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A filled shape that gives a little under the finger.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    this.color = Colors.transparent,
    this.shape = const StadiumBorder(),
    this.pressedScale = .88,
    this.label,
  });

  /// Null disables it.
  final VoidCallback? onTap;
  final Color color;
  final ShapeBorder shape;
  final double pressedScale;

  /// Read by screen readers instead of the child. Required for icons.
  final String? label;
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.onTap != null,
    label: widget.label,
    child: AnimatedScale(
      scale: _isPressed && !MediaQuery.disableAnimationsOf(context)
          ? widget.pressedScale
          : 1,
      duration: const Duration(milliseconds: 200),
      curve: appEase,
      child: Material(
        color: widget.color,
        shape: widget.shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (isPressed) =>
              setState(() => _isPressed = isPressed),
          child: ExcludeSemantics(
            excluding: widget.label != null,
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

/// The one main action of a surface.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.color,
    required this.onColor,
  }) : _isQuiet = false;

  /// An outline only, for the action that is there but not suggested.
  const BigButton.quiet({
    super.key,
    required this.label,
    required this.onTap,
    required this.onColor,
  }) : color = Colors.transparent,
       _isQuiet = true;

  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color onColor;
  final bool _isQuiet;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    pressedScale: .97,
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(31),
      side: _isQuiet ? BorderSide(color: onColor, width: 2.5) : BorderSide.none,
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 62,
        minWidth: double.infinity,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Center(
          heightFactor: 1,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: archivo(19, weight: 800, color: onColor),
          ),
        ),
      ),
    ),
  );
}
