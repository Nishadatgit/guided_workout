import '../../workout/domain/engine/workout_plan.dart';

final class Exercise {
  const Exercise({this.id, required this.name, required this.plan});

  /// Null until first saved.
  final int? id;
  final String name;
  final WorkoutPlan plan;

  Exercise copyWith({int? id, String? name, WorkoutPlan? plan}) => Exercise(
    id: id ?? this.id,
    name: name ?? this.name,
    plan: plan ?? this.plan,
  );

  @override
  bool operator ==(Object other) =>
      other is Exercise &&
      other.id == id &&
      other.name == name &&
      other.plan == plan;

  @override
  int get hashCode => Object.hash(id, name, plan);
}
