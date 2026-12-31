import 'package:material_ui/material_ui.dart';

/// Fades the workout in over the list, and out again.
Route<void> workoutRoute({required WidgetBuilder builder}) => PageRouteBuilder(
  transitionDuration: const Duration(milliseconds: 600),
  reverseTransitionDuration: const Duration(milliseconds: 600),
  pageBuilder: (context, _, _) => builder(context),
  transitionsBuilder: (_, animation, _, child) => FadeTransition(
    opacity: animation.drive(CurveTween(curve: Curves.ease)),
    child: child,
  ),
);
