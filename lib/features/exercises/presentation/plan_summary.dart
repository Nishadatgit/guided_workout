import '../../../l10n/app_localizations.dart';
import '../../workout/domain/engine/workout_plan.dart';

/// "2 sets of 3, 10 s hold"
String planSummary(AppLocalizations l10n, WorkoutPlan plan) =>
    switch (plan.style) {
      HoldStyle(:final seconds) => l10n.holdSummary(
        plan.sets,
        plan.reps,
        seconds,
      ),
      TempoStyle(:final paceSeconds) => l10n.tempoSummary(
        plan.sets,
        plan.reps,
        paceSeconds,
      ),
    };
