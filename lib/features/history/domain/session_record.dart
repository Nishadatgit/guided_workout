/// One finished workout, or one stopped early with at least a rep done.
final class SessionRecord {
  const SessionRecord({
    this.id,
    required this.exerciseName,
    required this.finishedAt,
    required this.sets,
    required this.repsPerSet,
    required this.completedReps,
  });

  final int? id;

  /// Copied, so renaming or deleting the exercise leaves the past alone.
  final String exerciseName;
  final DateTime finishedAt;
  final int sets;
  final int repsPerSet;
  final int completedReps;

  int get plannedReps => sets * repsPerSet;
  int get completedSets => completedReps ~/ repsPerSet;
  bool get isComplete => completedReps >= plannedReps;
}
