import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/display_text.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/rep_marks.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/engine/workout_snapshot.dart';

/// What was done, once it is done.
class WorkoutSummary extends StatefulWidget {
  const WorkoutSummary({
    super.key,
    required this.exerciseName,
    required this.snapshot,
    required this.onDone,
  });

  final String exerciseName;
  final WorkoutSnapshot snapshot;
  final VoidCallback onDone;

  @override
  State<WorkoutSummary> createState() => _WorkoutSummaryState();
}

class _WorkoutSummaryState extends State<WorkoutSummary>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  late final _marks = CurvedAnimation(
    parent: _controller,
    curve: const Interval(.26, 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    MediaQuery.disableAnimationsOf(context)
        ? _controller.value = 1
        : _controller.forward();
  }

  @override
  void dispose() {
    _marks.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final WorkoutSnapshot(:sets, :reps, :completedReps) = widget.snapshot;
    final isComplete = widget.snapshot.phase == WorkoutPhase.complete;
    final total = sets * reps;
    return _EndPage(
      entrance: _controller,
      title: isComplete ? l10n.workoutComplete : l10n.stoppedEarly,
      body: isComplete
          ? l10n.completeSummary(
              l10n.setCount(sets),
              l10n.repCount(total),
              widget.exerciseName,
            )
          : l10n.partialSummary(completedReps, total, widget.exerciseName),
      buttonLabel: l10n.done,
      onButton: widget.onDone,
      below: RepMarks(
        sets: sets,
        reps: reps,
        completed: completedReps,
        markSize: const Size(18, 34),
        setGap: 16,
        done: colors.ink,
        notDone: colors.ink.withValues(alpha: .22),
        growth: _marks,
      ),
    );
  }
}

class WorkoutStartFailure extends StatelessWidget {
  const WorkoutStartFailure({super.key, required this.onLeave});

  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _EndPage(
      entrance: kAlwaysCompleteAnimation,
      title: l10n.startFailedTitle,
      body: l10n.startFailedBody,
      buttonLabel: l10n.backToExercises,
      onButton: onLeave,
    );
  }
}

class _EndPage extends StatelessWidget {
  const _EndPage({
    required this.entrance,
    required this.title,
    required this.body,
    required this.buttonLabel,
    required this.onButton,
    this.below,
  });

  final Animation<double> entrance;
  final String title;
  final String body;
  final String buttonLabel;
  final VoidCallback onButton;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final scale = (size.shortestSide / 390).clamp(.75, 1.3);
    return AnimatedBuilder(
      animation: entrance,
      builder: (context, child) {
        final t = appEase.transform(
          const Interval(.15, .5).transform(entrance.value),
        );
        return Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - t)),
            child: child,
          ),
        );
      },
      child: SafeArea(
        minimum: const EdgeInsets.only(bottom: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(
                        top: size.height * .13,
                        bottom: 20,
                      ),
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DisplayText(
                              title,
                              style: archivo(
                                62 * scale,
                                weight: 850,
                                height: .95,
                                tracking: -.02,
                                color: colors.ink,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              body,
                              style: archivo(
                                22,
                                weight: 650,
                                color: colors.ink,
                              ),
                            ),
                            if (below case final below?) ...[
                              const SizedBox(height: 28),
                              below,
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  BigButton(
                    label: buttonLabel,
                    onTap: onButton,
                    color: colors.ink,
                    onColor: colors.ground,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
