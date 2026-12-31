import 'workout_command.dart';

/// What the lock screen shows. Text arrives already localised.
final class WorkoutStatus {
  const WorkoutStatus({
    required this.title,
    required this.detail,
    required this.isPaused,
    required this.canGoNext,
    required this.canSkipRest,
  });

  final String title;
  final String detail;
  final bool isPaused;
  final bool canGoNext;
  final bool canSkipRest;

  @override
  bool operator ==(Object other) =>
      other is WorkoutStatus &&
      other.title == title &&
      other.detail == detail &&
      other.isPaused == isPaused &&
      other.canGoNext == canGoNext &&
      other.canSkipRest == canSkipRest;

  @override
  int get hashCode =>
      Object.hash(title, detail, isPaused, canGoNext, canSkipRest);
}

/// Keeps the workout alive outside the app: in the background, on the lock
/// screen and on headset buttons.
abstract interface class WorkoutHost {
  Future<void> start(WorkoutStatus status);
  void update(WorkoutStatus status);
  Future<void> stop();

  /// Presses from outside the app.
  Stream<WorkoutCommand> get commands;
}
