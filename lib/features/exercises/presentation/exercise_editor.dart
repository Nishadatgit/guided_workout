import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../l10n/app_localizations.dart';
import '../../workout/domain/engine/workout_plan.dart';
import '../domain/exercise.dart';
import 'exercise_draft.dart';
import 'number_stepper.dart';
import 'plan_summary.dart';

/// Rises over the list, like the sheet it is.
Route<void> exerciseEditorRoute({
  Exercise? exercise,
  required Future<bool> Function(Exercise) onSave,
  VoidCallback? onDelete,
}) => PageRouteBuilder(
  fullscreenDialog: true,
  transitionDuration: const Duration(milliseconds: 460),
  reverseTransitionDuration: const Duration(milliseconds: 320),
  pageBuilder: (_, _, _) =>
      ExerciseEditor(exercise: exercise, onSave: onSave, onDelete: onDelete),
  transitionsBuilder: (context, animation, _, child) =>
      MediaQuery.disableAnimationsOf(context)
      ? FadeTransition(opacity: animation, child: child)
      : SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
            CurvedAnimation(
              parent: animation,
              curve: appEase,
              reverseCurve: Curves.easeInCubic,
            ),
          ),
          child: child,
        ),
);

class ExerciseEditor extends StatefulWidget {
  const ExerciseEditor({
    super.key,
    this.exercise,
    required this.onSave,
    this.onDelete,
  });

  /// Null for a new one.
  final Exercise? exercise;

  /// False keeps the editor open, so nothing typed is lost.
  final Future<bool> Function(Exercise) onSave;
  final VoidCallback? onDelete;

  @override
  State<ExerciseEditor> createState() => _ExerciseEditorState();
}

class _ExerciseEditorState extends State<ExerciseEditor>
    with SingleTickerProviderStateMixin {
  static const _maxNameLength = 40;

  late final _name = TextEditingController(text: widget.exercise?.name);
  final _nameFocus = FocusNode();
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late ExerciseDraft _draft = switch (widget.exercise) {
    final exercise? => ExerciseDraft.of(exercise.plan),
    null => ExerciseDraft.blank(),
  };
  late final _originalPlan = _draft.plan;
  bool _isNameMissing = false;
  bool _isSaving = false;

  bool get _isChanged =>
      _name.text.trim() != (widget.exercise?.name ?? '') ||
      _draft.plan != _originalPlan;

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _edit(ExerciseDraft draft) => setState(() => _draft = draft);

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _isNameMissing = true);
      _nameFocus.requestFocus();
      if (!MediaQuery.disableAnimationsOf(context)) {
        await _shake.forward(from: 0);
      }
      return;
    }
    if (_isSaving) return;
    _isSaving = true;
    final isSaved = await widget.onSave(
      Exercise(id: widget.exercise?.id, name: name, plan: _draft.plan),
    );
    _isSaving = false;
    if (!mounted) return;
    if (isSaved) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).exercisesSaveFailed),
        ),
      );
    }
  }

  Future<void> _confirmLeaving() async {
    final l10n = AppLocalizations.of(context);
    final isLeaving = await showDialog<bool>(
      context: context,
      barrierColor: scrim,
      builder: (context) => AlertDialog(
        title: Text(l10n.discardTitle),
        content: Text(l10n.discardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.discardConfirm),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.discardCancel),
          ),
        ],
      ),
    );
    if (mounted && (isLeaving ?? false)) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_isChanged,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeaving();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Pressable(
                        label: l10n.close,
                        onTap: () => Navigator.maybePop(context),
                        child: const SizedBox.square(
                          dimension: 52,
                          child: Center(child: AppIcon(AppGlyph.close)),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _fields(l10n),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: _Footer(plan: _draft.plan, onSave: _save),
      ),
    );
  }

  List<Widget> _fields(AppLocalizations l10n) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    NumberStepper stepper(PlanField field, String label, {String? unit}) =>
        NumberStepper(
          field: field,
          label: label,
          unit: unit,
          value: _draft[field],
          onChanged: (value) => _edit(_draft.withValue(field, value)),
        );
    final nameStyle = archivo(
      30,
      weight: 800,
      width: 108,
      tracking: -.02,
      color: colors.ink,
    );
    return [
      AnimatedBuilder(
        animation: _shake,
        builder: (context, child) => Transform.translate(
          offset: Offset(
            -7 * math.sin(_shake.value * 3 * math.pi) * (1 - _shake.value),
            0,
          ),
          child: child,
        ),
        child: Semantics(
          label: l10n.nameLabel,
          child: TextField(
            controller: _name,
            focusNode: _nameFocus,
            style: nameStyle,
            maxLength: _maxNameLength,
            minLines: 1,
            maxLines: 3,
            keyboardType: TextInputType.text,
            inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() => _isNameMissing = false),
            decoration: InputDecoration(
              hintText: l10n.nameHint,
              hintStyle: nameStyle.copyWith(color: colors.inkSoft),
              hintMaxLines: 2,
              counterText: '',
              errorText: _isNameMissing ? l10n.nameMissing : null,
              errorStyle: text.titleSmall!.copyWith(color: colors.ink),
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              enabledBorder: _underline(colors.ink),
              focusedBorder: _underline(colors.go),
              errorBorder: _underline(colors.go),
              focusedErrorBorder: _underline(colors.go),
            ),
          ),
        ),
      ),
      const SizedBox(height: 24),
      SegmentedChoice(
        options: {false: l10n.styleHold, true: l10n.styleTempo},
        selected: _draft.isTempo,
        onSelected: (isTempo) => _edit(_draft.withStyle(isTempo: isTempo)),
      ),
      const SizedBox(height: 8),
      stepper(PlanField.sets, l10n.fieldSets),
      stepper(PlanField.reps, l10n.fieldReps),
      _Fold(
        isOpen: !_draft.isTempo,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            stepper(PlanField.hold, l10n.fieldHold, unit: l10n.unitSeconds),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: colors.rule, width: 1.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.advanceTitle, style: text.titleMedium),
                  const SizedBox(height: 12),
                  SegmentedChoice(
                    options: {
                      false: l10n.advanceManual,
                      true: l10n.advanceAuto,
                    },
                    selected: _draft.isAuto,
                    onSelected: (isAuto) =>
                        _edit(_draft.withStyle(isAuto: isAuto)),
                  ),
                ],
              ),
            ),
            _Fold(
              isOpen: _draft.isAuto,
              child: stepper(
                PlanField.gap,
                l10n.fieldGap,
                unit: l10n.unitSeconds,
              ),
            ),
          ],
        ),
      ),
      _Fold(
        isOpen: _draft.isTempo,
        child: stepper(PlanField.pace, l10n.fieldPace, unit: l10n.unitSeconds),
      ),
      stepper(PlanField.rest, l10n.fieldRest, unit: l10n.unitSeconds),
      if (widget.onDelete case final onDelete?)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                onDelete();
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(48, 52),
                textStyle: text.titleMedium,
              ),
              icon: const AppIcon(AppGlyph.trash),
              label: Text(l10n.deleteExercise),
            ),
          ),
        ),
    ];
  }

  static UnderlineInputBorder _underline(Color color) =>
      UnderlineInputBorder(borderSide: BorderSide(color: color, width: 3));
}

class _Footer extends StatelessWidget {
  const _Footer({required this.plan, required this.onSave});

  final WorkoutPlan plan;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final minutes = math.max(
      1,
      (estimateDuration(plan).inSeconds / Duration.secondsPerMinute).round(),
    );
    final summary = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(planSummary(l10n, plan), style: text.titleSmall),
        Text(
          l10n.durationEstimate(minutes),
          style: text.bodyMedium!.copyWith(color: colors.inkSoft),
        ),
      ],
    );
    final button = BigButton(
      label: l10n.saveExercise,
      onTap: onSave,
      color: colors.go,
      onColor: colors.onGo,
    );
    return ColoredBox(
      color: colors.raise,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              // The fields above matter more than a very large summary.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                // Side by side where height is scarce, as on a phone on its side.
                child: MediaQuery.sizeOf(context).height < 480
                    ? Row(
                        children: [
                          Expanded(child: summary),
                          const SizedBox(width: 16),
                          Expanded(child: button),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [summary, const SizedBox(height: 12), button],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens and closes to make room for fields that only sometimes apply.
class _Fold extends StatelessWidget {
  const _Fold({required this.isOpen, required this.child});

  final bool isOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(end: isOpen ? 1.0 : 0.0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 400),
    curve: appEase,
    builder: (context, open, child) => Visibility(
      visible: open > 0,
      maintainState: true,
      child: ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: open,
          child: Opacity(opacity: open, child: child),
        ),
      ),
    ),
    child: ExcludeFocus(excluding: !isOpen, child: child),
  );
}
