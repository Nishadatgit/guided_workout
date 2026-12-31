import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/app_icon.dart';
import '../features/exercises/domain/exercise.dart';
import '../features/exercises/presentation/exercises_screen.dart';
import '../features/history/presentation/history_cubit.dart';
import '../features/history/presentation/history_screen.dart';
import '../features/settings/presentation/settings_cubit.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/workout/presentation/workout_cubit.dart';
import '../features/workout/presentation/workout_route.dart';
import '../features/workout/presentation/workout_screen.dart';
import '../features/workout/presentation/workout_words.dart';
import '../l10n/app_localizations.dart';
import 'app_dependencies.dart';

/// The three main destinations, and the way from them into a workout.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  Future<void> _startWorkout(Exercise exercise) async {
    final AppDependencies(:voicePacks, :history, :createSpeaker, :createHost) =
        widget.dependencies;
    final settings = context.read<SettingsCubit>().state;
    final l10n = AppLocalizations.of(context);
    final historyCubit = context.read<HistoryCubit>();
    final voice = voicePacks.firstWhere(
      (pack) => pack.id == settings.voicePackId,
      orElse: () => voicePacks.first,
    );
    ScaffoldMessenger.of(context).clearSnackBars();
    await Navigator.push(
      context,
      workoutRoute(
        builder: (_) => BlocProvider(
          create: (_) => WorkoutCubit(
            exercise: exercise,
            speaker: createSpeaker(voice, settings),
            host: createHost(settings),
            history: history,
            describe: (snapshot) =>
                lockScreenStatus(l10n, exercise.name, snapshot),
          ),
          child: const WorkoutScreen(),
        ),
      ),
    );
    await historyCubit.load();
  }

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final insets = MediaQuery.paddingOf(context);
    final hasRail = size.width >= 600;
    final destinations = [
      (AppGlyph.exercises, l10n.exercisesTitle),
      (AppGlyph.history, l10n.historyTitle),
      (AppGlyph.settings, l10n.settingsTitle),
    ];
    // Room below for the "new exercise" button.
    final padding = EdgeInsets.fromLTRB(20, insets.top + 20, 20, 110);

    final pages = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Stack(
          children: [
            for (final (i, page) in [
              ExercisesScreen(padding: padding, onStart: _startWorkout),
              HistoryScreen(padding: padding),
              SettingsScreen(
                padding: padding,
                voicePacks: widget.dependencies.voicePacks,
              ),
            ].indexed)
              Positioned.fill(
                child: _Page(position: i - _index, child: page),
              ),
          ],
        ),
      ),
    );

    return Scaffold(
      body: hasRail
          ? Row(
              children: [
                NavigationRail(
                  labelType: NavigationRailLabelType.all,
                  scrollable: true,
                  selectedIndex: _index,
                  onDestinationSelected: _select,
                  destinations: [
                    for (final (glyph, label) in destinations)
                      NavigationRailDestination(
                        icon: AppIcon(glyph),
                        label: Text(label),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                      ),
                  ],
                ),
                Expanded(
                  child: SafeArea(
                    top: false,
                    bottom: false,
                    left: false,
                    child: pages,
                  ),
                ),
              ],
            )
          : pages,
      bottomNavigationBar: hasRail
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: [
                for (final (glyph, label) in destinations)
                  NavigationDestination(icon: AppIcon(glyph), label: label),
              ],
            ),
      floatingActionButton: _index == 0
          ? FloatingActionButton.extended(
              onPressed: () => ExercisesScreen.edit(context),
              icon: const AppIcon(AppGlyph.plus),
              label: Text(l10n.newExercise),
            )
          : null,
    );
  }
}

/// One destination. The others wait to the side, faded out but kept as they
/// were, so coming back finds the same scroll position.
class _Page extends StatelessWidget {
  const _Page({required this.position, required this.child});

  /// 0 when showing; its sign is the side it waits on.
  final int position;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isShown = position == 0;
    final isStill = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      ignoring: !isShown,
      child: ExcludeFocus(
        excluding: !isShown,
        child: ExcludeSemantics(
          excluding: !isShown,
          child: AnimatedSlide(
            offset: Offset(isStill ? 0 : position.sign * .07, 0),
            duration: const Duration(milliseconds: 360),
            curve: appEase,
            child: AnimatedOpacity(
              opacity: isShown ? 1 : 0,
              duration: Duration(milliseconds: isShown ? 240 : 160),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
