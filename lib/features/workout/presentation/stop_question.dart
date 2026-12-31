import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/display_text.dart';
import '../../../core/widgets/pressable.dart';
import '../../../l10n/app_localizations.dart';

/// Asks before a workout is thrown away. Part of the screen rather than a
/// route, because a headset press can open and answer it too.
class StopQuestion extends StatelessWidget {
  const StopQuestion({
    super.key,
    required this.isOpen,
    required this.completedReps,
    required this.onKeepGoing,
    required this.onStop,
  });

  final bool isOpen;
  final int completedReps;
  final VoidCallback onKeepGoing;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final isStill = MediaQuery.disableAnimationsOf(context);
    Duration time(int ms) =>
        isStill ? Duration.zero : Duration(milliseconds: ms);

    return IgnorePointer(
      ignoring: !isOpen,
      child: ExcludeFocus(
        excluding: !isOpen,
        child: ExcludeSemantics(
          excluding: !isOpen,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: isOpen ? 1 : 0,
                  duration: time(250),
                  child: GestureDetector(
                    onTap: onKeepGoing,
                    excludeFromSemantics: true,
                    child: const ColoredBox(color: scrim),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedSlide(
                  offset: Offset(0, isOpen ? 0 : 1.05),
                  duration: time(420),
                  curve: appEase,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Semantics(
                      scopesRoute: true,
                      namesRoute: true,
                      explicitChildNodes: true,
                      label: l10n.stopQuestion,
                      child: Material(
                        color: colors.raise,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: SafeArea(
                          top: false,
                          minimum: const EdgeInsets.only(bottom: 26),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(22, 30, 22, 8),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                DisplayText(
                                  l10n.stopQuestion,
                                  style: text.headlineMedium!,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  completedReps == 0
                                      ? l10n.stopLosesNothing
                                      : l10n.stopKeeps(completedReps),
                                  style: text.bodyLarge!.copyWith(
                                    color: colors.inkSoft,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                BigButton(
                                  label: l10n.keepGoing,
                                  onTap: onKeepGoing,
                                  color: colors.go,
                                  onColor: colors.onGo,
                                ),
                                const SizedBox(height: 12),
                                BigButton.quiet(
                                  label: l10n.stopWorkout,
                                  onTap: onStop,
                                  onColor: colors.ink,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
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
