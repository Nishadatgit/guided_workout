import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics/haptics.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/display_text.dart';
import '../../../core/widgets/load_state.dart';
import '../../../core/widgets/pressable.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/exercise.dart';
import 'exercise_editor.dart';
import 'exercises_cubit.dart';
import 'plan_summary.dart';

class ExercisesScreen extends StatelessWidget {
  const ExercisesScreen({
    super.key,
    required this.padding,
    required this.onStart,
  });

  final EdgeInsets padding;
  final ValueChanged<Exercise> onStart;

  /// Opens the editor, for a new exercise unless one is given.
  static void edit(BuildContext context, [Exercise? exercise]) {
    final cubit = context.read<ExercisesCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    Navigator.push(
      context,
      exerciseEditorRoute(
        exercise: exercise,
        onSave: cubit.save,
        onDelete: exercise == null
            ? null
            : () => _delete(cubit, messenger, l10n, exercise),
      ),
    );
  }

  static Future<void> _delete(
    ExercisesCubit cubit,
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
    Exercise exercise,
  ) async {
    void sayFailed() => messenger.showSnackBar(
      SnackBar(content: Text(l10n.exercisesSaveFailed)),
    );

    final index = await cubit.delete(exercise.id!);
    messenger.hideCurrentSnackBar();
    if (index == null) return sayFailed();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.exerciseDeleted(exercise.name)),
        persist: false,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () async {
            if (!await cubit.restore(exercise, index)) sayFailed();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = DisplayText(
      l10n.exercisesTitle,
      style: Theme.of(context).textTheme.headlineLarge!,
    );
    Widget page(Widget body) =>
        ListView(padding: padding, children: [title, body]);

    return switch (context.watch<ExercisesCubit>().state) {
      Loading() => page(const LoadingRows()),
      LoadFailed() => page(
        ListMessage(
          body: l10n.exercisesLoadFailed,
          onRetry: context.read<ExercisesCubit>().load,
        ),
      ),
      Loaded(value: []) => page(
        ListMessage(
          title: l10n.emptyExercisesTitle,
          body: l10n.emptyExercisesBody,
        ),
      ),
      Loaded(value: final exercises) => _list(context, title, exercises),
    };
  }

  Widget _list(BuildContext context, Widget title, List<Exercise> exercises) {
    final haptics = context.read<Haptics>();
    return ReorderableListView.builder(
      padding: padding,
      header: Padding(padding: const EdgeInsets.only(bottom: 4), child: title),
      buildDefaultDragHandles: false,
      itemCount: exercises.length,
      onReorderStart: (_) => haptics.play(HapticMoment.selection),
      onReorderEnd: (_) => haptics.play(HapticMoment.selection),
      onReorderItem: (from, to) async {
        final messenger = ScaffoldMessenger.of(context);
        final failed = AppLocalizations.of(context).exercisesSaveFailed;
        if (!await context.read<ExercisesCubit>().move(from, to)) {
          messenger.showSnackBar(SnackBar(content: Text(failed)));
        }
      },
      proxyDecorator: (child, _, animation) => _Lifted(animation, child: child),
      itemBuilder: (context, index) {
        final exercise = exercises[index];
        return ReorderableDelayedDragStartListener(
          key: ValueKey(exercise.id),
          index: index,
          child: _ExerciseRow(
            exercise,
            index: index,
            onEdit: () => edit(context, exercise),
            onStart: () => onStart(exercise),
          ),
        );
      },
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow(
    this.exercise, {
    required this.index,
    required this.onEdit,
    required this.onStart,
  });

  final Exercise exercise;
  final int index;
  final VoidCallback onEdit;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.rule, width: 1.5)),
        ),
        child: Row(
          children: [
            // Screen readers move rows with the list's own actions.
            ExcludeSemantics(
              child: ReorderableDragStartListener(
                index: index,
                child: Container(
                  // The target reaches past the drawn lines without
                  // pushing the name in.
                  width: 40,
                  height: 56,
                  color: Colors.transparent,
                  alignment: AlignmentDirectional.centerStart,
                  child: AppIcon(AppGlyph.grip, color: colors.inkSoft),
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                button: true,
                child: InkWell(
                  onTap: onEdit,
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DisplayText(exercise.name, style: text.titleLarge!),
                        Text(
                          planSummary(l10n, exercise.plan),
                          style: text.bodyMedium!.copyWith(
                            color: colors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Pressable(
              label: l10n.startExercise(exercise.name),
              color: colors.go,
              shape: const CircleBorder(),
              onTap: onStart,
              child: SizedBox.square(
                dimension: 60,
                child: Center(
                  child: AppIcon(AppGlyph.play, size: 26, color: colors.onGo),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row while it is being dragged.
class _Lifted extends StatelessWidget {
  const _Lifted(this.animation, {required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isStill = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final lift = appEase.transform(animation.value);
        return Transform.scale(
          scale: isStill ? 1 : 1 + .02 * lift,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.of(context).raise,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x73061814).withValues(alpha: .4 * lift),
                  offset: const Offset(0, 14),
                  blurRadius: 26,
                  spreadRadius: -12,
                ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
