import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics/haptics.dart';
import '../../../core/theme/ambient_palette.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/swap.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/cue_speaker.dart';
import '../domain/engine/workout_snapshot.dart';
import '../domain/workout_command.dart';
import 'ambient_field.dart';
import 'rep_bars.dart';
import 'stop_question.dart';
import 'workout_cubit.dart';
import 'workout_end.dart';
import 'workout_haptics.dart';
import 'workout_motion.dart';
import 'workout_number.dart';
import 'workout_words.dart';

/// Shows and controls the [WorkoutCubit] above it, starting it on arrival.
///
/// Text here is sized to the space instead of the system font setting: it is
/// already far larger than that setting goes.
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen>
    with SingleTickerProviderStateMixin {
  late final _cubit = context.read<WorkoutCubit>();
  late WorkoutState _last = _cubit.state;
  WorkoutMotion? _motion;
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  @override
  void dispose() {
    _motion?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      await _cubit.start();
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'workout',
          context: ErrorDescription('while starting a workout'),
        ),
      );
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  void _updateMotion() {
    final look = AmbientLook(
      moodOf(_cubit.state.snapshot.phase),
      Theme.of(context).brightness,
    );
    final motion = _motion ??= WorkoutMotion(
      vsync: this,
      read: () => _cubit.liveSnapshot,
      style: _cubit.exercise.plan.style,
      look: look,
    );
    motion.update(
      look: look,
      isReduced: MediaQuery.disableAnimationsOf(context),
    );
  }

  void _onState(BuildContext context, WorkoutState state) {
    if (hapticFor(_last, state) case final moment?) {
      context.read<Haptics>().play(moment);
    }
    _last = state;
    _updateMotion();
    // Nothing was done, so there is nothing to look back on.
    if (state.snapshot.phase == WorkoutPhase.stopped &&
        state.snapshot.completedReps == 0) {
      _leave();
    }
  }

  void _leave() => Navigator.pop(context);

  void _next() {
    final before = _cubit.state.snapshot;
    _cubit.dispatch(WorkoutCommand.next);
    if (isNextAccepted(before, _cubit.state.snapshot)) {
      context.read<Haptics>().play(HapticMoment.nextAccepted);
    }
  }

  void _onBack() {
    final state = _cubit.state;
    if (_hasFailed ||
        state.snapshot.isFinished ||
        state.snapshot.phase == WorkoutPhase.idle) {
      _leave();
    } else {
      _cubit.dispatch(
        state.isConfirmingStop
            ? WorkoutCommand.cancelStop
            : WorkoutCommand.stop,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBars(Theme.of(context).brightness),
        child: Material(
          type: MaterialType.transparency,
          child: BlocConsumer<WorkoutCubit, WorkoutState>(
            listener: _onState,
            builder: (context, state) => LayoutBuilder(
              builder: (context, constraints) =>
                  _build(context, state, constraints.biggest),
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(BuildContext context, WorkoutState state, Size size) {
    final snapshot = state.snapshot;
    final isOver = snapshot.isFinished || _hasFailed;
    final isWide = size.width > size.height;
    return Stack(
      fit: StackFit.expand,
      children: [
        AmbientField(_motion!),
        ExcludeSemantics(
          excluding: state.isConfirmingStop || isOver,
          child: ExcludeFocus(
            excluding: state.isConfirmingStop || isOver,
            child: IgnorePointer(
              ignoring: isOver,
              child: AnimatedOpacity(
                opacity: isOver ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: _Stage(
                  state: state,
                  motion: _motion!,
                  exerciseName: _cubit.exercise.name,
                  size: size,
                  isWide: isWide,
                  onNext: _next,
                  onCommand: _cubit.dispatch,
                  onStop: _onBack,
                ),
              ),
            ),
          ),
        ),
        if (_hasFailed)
          WorkoutStartFailure(onLeave: _leave)
        else if (snapshot.phase == WorkoutPhase.complete ||
            (snapshot.phase == WorkoutPhase.stopped &&
                snapshot.completedReps > 0))
          WorkoutSummary(
            exerciseName: _cubit.exercise.name,
            snapshot: snapshot,
            onDone: _leave,
          ),
        StopQuestion(
          isOpen: state.isConfirmingStop,
          completedReps: snapshot.completedReps,
          onKeepGoing: () => _cubit.dispatch(WorkoutCommand.cancelStop),
          onStop: () => _cubit.dispatch(WorkoutCommand.confirmStop),
        ),
      ],
    );
  }
}

/// Everything on top of the field while the workout runs.
class _Stage extends StatelessWidget {
  const _Stage({
    required this.state,
    required this.motion,
    required this.exerciseName,
    required this.size,
    required this.isWide,
    required this.onNext,
    required this.onCommand,
    required this.onStop,
  });

  /// Share of a wide screen given to the word and the number.
  static const wideSplit = .56;

  final WorkoutState state;
  final WorkoutMotion motion;
  final String exerciseName;
  final Size size;
  final bool isWide;
  final VoidCallback onNext;
  final ValueChanged<WorkoutCommand> onCommand;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final snapshot = state.snapshot;
    // 1 on the phone the screen was drawn for.
    final scale =
        (isWide
                ? size.height / 520
                : math.min(size.width / 390, size.height / 780))
            .clamp(.62, 1.5);

    final word = Padding(
      padding: EdgeInsets.only(top: isWide ? 0 : 10 * scale),
      child: _Word(stateWord(l10n, snapshot), height: 76 * scale),
    );
    final number = WorkoutNumber(snapshot, color: colors.ink);
    final position = [
      _Position(snapshot, scale: scale),
      SizedBox(height: 18 * scale),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: isWide ? 28 : 14),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(double.infinity, 12 * scale),
            painter: RepBarsPainter(
              motion.reps,
              reps: snapshot.reps,
              ink: colors.ink,
            ),
          ),
        ),
      ),
    ];
    final controls = _Controls(snapshot, scale: scale, onCommand: onCommand);

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: snapshot.canGoNext,
            label: snapshot.canGoNext
                ? l10n.startNextRep
                : stateWord(l10n, snapshot),
            value: positionText(l10n, snapshot),
            onTap: snapshot.canGoNext ? onNext : null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onNext,
            ),
          ),
          SafeArea(
            minimum: EdgeInsets.only(bottom: isWide ? 8 : 20 * scale),
            child: Column(
              children: [
                _TopBar(
                  exerciseName: exerciseName,
                  interruption: state.interruption,
                  onStop: onStop,
                ),
                Expanded(
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: (wideSplit * 100).round(),
                              child: _Passive(
                                child: Column(
                                  children: [
                                    word,
                                    Expanded(child: number),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              flex: ((1 - wideSplit) * 100).round(),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _Passive(child: Column(children: position)),
                                  controls,
                                ],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(
                              child: _Passive(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Column(
                                    children: [
                                      word,
                                      Expanded(child: number),
                                      ...position,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            controls,
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Only for show: touches fall through to the "next" area behind it, which
/// also speaks for it to screen readers.
class _Passive extends StatelessWidget {
  const _Passive({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: ExcludeSemantics(child: child));
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.exerciseName,
    required this.interruption,
    required this.onStop,
  });

  final String exerciseName;
  final AudioInterruption? interruption;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The name gives way for as long as there is something to explain.
    final title = switch (interruption) {
      null => exerciseName,
      AudioInterruption.otherAudio => l10n.pausedByOtherAudio,
      AudioInterruption.outputLost => l10n.pausedByOutputLost,
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 22, end: 8),
      child: Row(
        children: [
          Expanded(
            child: IgnorePointer(
              child: Semantics(
                liveRegion: interruption != null,
                child: Swap(
                  id: title,
                  motion: SwapMotion.word,
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: archivo(
                        18,
                        weight: 700,
                        height: 1.15,
                        color: AppColors.of(context).ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Pressable(
            label: l10n.stopWorkout,
            onTap: onStop,
            child: const SizedBox.square(
              dimension: 52,
              child: Center(child: AppIcon(AppGlyph.close, size: 30)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Word extends StatelessWidget {
  const _Word(this.word, {required this.height});

  final String word;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: Swap(
      id: word,
      motion: SwapMotion.word,
      child: SizedBox(
        height: height,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            word,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: archivo(
              height * .87,
              weight: 850,
              height: 1.1,
              tracking: -.03,
              color: AppColors.of(context).ink,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Position extends StatelessWidget {
  const _Position(this.snapshot, {required this.scale});

  final WorkoutSnapshot snapshot;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: double.infinity,
      height: 56 * scale,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            _part(context, snapshot.set, (number) {
              return l10n.setProgress(number, snapshot.sets);
            }),
            SizedBox(width: 34 * scale),
            _part(context, snapshot.rep, (number) {
              return l10n.repProgress(number, snapshot.reps);
            }),
          ],
        ),
      ),
    );
  }

  /// Sets [number] large inside the sentence, wherever the language puts it.
  Widget _part(
    BuildContext context,
    int number,
    String Function(String) sentence,
  ) {
    const mark = '\u0001';
    final [before, after] = sentence(mark).split(mark);
    final color = AppColors.of(context).ink;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: before),
          TextSpan(
            text: '$number',
            style: archivo(
              52 * scale,
              weight: 850,
              height: 1,
              tracking: -.03,
              color: color,
              tabular: true,
            ),
          ),
          TextSpan(text: after),
        ],
      ),
      textScaler: TextScaler.noScaling,
      style: archivo(
        22 * scale,
        weight: 700,
        height: 1,
        color: color,
      ).copyWith(wordSpacing: 4 * scale),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls(
    this.snapshot, {
    required this.scale,
    required this.onCommand,
  });

  final WorkoutSnapshot snapshot;
  final double scale;
  final ValueChanged<WorkoutCommand> onCommand;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isPaused = snapshot.isPaused;
    final isResting = snapshot.canSkipRest;
    VoidCallback? send(WorkoutCommand command, {bool when = true}) =>
        when ? () => onCommand(command) : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 22 * scale, 12, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 14 * scale,
        children: [
          _Control(
            glyph: AppGlyph.repeat,
            label: l10n.repeatRep,
            scale: scale,
            onTap: send(WorkoutCommand.repeatRep, when: snapshot.canRepeat),
          ),
          _Control(
            glyph: isPaused ? AppGlyph.play : AppGlyph.pause,
            label: isPaused ? l10n.resume : l10n.pause,
            scale: scale,
            isMain: true,
            onTap: send(
              isPaused ? WorkoutCommand.resume : WorkoutCommand.pause,
            ),
          ),
          _Control(
            glyph: AppGlyph.skip,
            label: isResting ? l10n.skipRest : l10n.nextRep,
            scale: scale,
            onTap: isResting
                ? send(WorkoutCommand.skipRest)
                : send(WorkoutCommand.next, when: snapshot.canGoNext),
          ),
        ],
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({
    required this.glyph,
    required this.label,
    required this.scale,
    required this.onTap,
    this.isMain = false,
  });

  final AppGlyph glyph;
  final String label;
  final double scale;
  final VoidCallback? onTap;
  final bool isMain;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final quiet = (isLight ? colors.line : colors.ground).withValues(
      alpha: .55,
    );
    final size = math.max(48.0, (isMain ? 88 : 68) * scale);
    return Flexible(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: 88 * scale,
          maxWidth: 116 * math.max(1, scale),
        ),
        child: AnimatedOpacity(
          opacity: onTap == null ? .32 : 1,
          duration: const Duration(milliseconds: 200),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Pressable(
                label: label,
                color: isMain ? colors.ink : quiet,
                shape: const CircleBorder(),
                onTap: onTap,
                child: SizedBox.square(
                  dimension: size,
                  child: Center(
                    child: AppIcon(
                      glyph,
                      size: size * (isMain ? .41 : .44),
                      stroke: glyph == AppGlyph.pause ? 4.5 : 2.25,
                      color: isMain ? colors.ground : colors.ink,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 6 * scale),
              ExcludeSemantics(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: archivo(
                    14 * scale.clamp(.9, 1.3),
                    weight: 700,
                    height: 1.15,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
