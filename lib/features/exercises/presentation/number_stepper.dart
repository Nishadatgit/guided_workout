import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics/haptics.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/swap.dart';
import '../../../l10n/app_localizations.dart';
import 'exercise_draft.dart';

/// A number with minus and plus, which repeat while held. Tapping the number
/// itself lets it be typed.
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    super.key,
    required this.field,
    required this.label,
    this.unit,
    required this.value,
    required this.onChanged,
  });

  final PlanField field;
  final String label;
  final String? unit;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  final _input = TextEditingController();
  late final _focus = FocusNode()..addListener(_onFocusChanged);
  bool _isTyping = false;
  int _direction = 1;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!_focus.hasFocus) setState(() => _isTyping = false);
  }

  void _step(int direction) {
    final next = widget.field.step(widget.value, direction);
    if (next == widget.value) return;
    context.read<Haptics>().play(HapticMoment.selection);
    setState(() => _direction = direction);
    widget.onChanged(next);
  }

  void _startTyping() {
    _input.value = TextEditingValue(
      text: '${widget.value}',
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: '${widget.value}'.length,
      ),
    );
    setState(() => _isTyping = true);
    _focus.requestFocus();
  }

  /// Kept up to date while typing, so saving straight away saves what is there.
  void _onTyped(String text) {
    if (int.tryParse(text) case final value?) widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final style = archivo(
      32,
      weight: 800,
      tracking: -.02,
      height: 1.2,
      color: colors.ink,
      tabular: true,
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 80),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.rule, width: 1.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.label, style: text.titleMedium),
                if (widget.unit case final unit?)
                  Text(
                    unit,
                    style: text.bodySmall!.copyWith(color: colors.inkSoft),
                  ),
              ],
            ),
          ),
          _RepeatButton(
            glyph: AppGlyph.minus,
            label: l10n.stepLess(widget.label),
            onStep: widget.value > widget.field.min ? () => _step(-1) : null,
          ),
          SizedBox(
            width: 78,
            child: _isTyping
                ? TextField(
                    controller: _input,
                    focusNode: _focus,
                    onChanged: _onTyped,
                    onSubmitted: (_) => _focus.unfocus(),
                    onTapOutside: (_) => _focus.unfocus(),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(
                        '${widget.field.max}'.length,
                      ),
                    ],
                    textAlign: TextAlign.center,
                    style: style,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: colors.ink, width: 3),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: colors.go, width: 3),
                      ),
                    ),
                  )
                : Semantics(
                    button: true,
                    label: '${widget.label}, ${widget.value}',
                    onTapHint: l10n.typeValue,
                    excludeSemantics: true,
                    onTap: _startTyping,
                    child: InkWell(
                      onTap: _startTyping,
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Center(
                          heightFactor: 1,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Swap(
                              id: widget.value,
                              motion: SwapMotion.nudge(_direction),
                              child: Text('${widget.value}', style: style),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          _RepeatButton(
            glyph: AppGlyph.plus,
            label: l10n.stepMore(widget.label),
            onStep: widget.value < widget.field.max ? () => _step(1) : null,
          ),
        ],
      ),
    );
  }
}

class _RepeatButton extends StatefulWidget {
  const _RepeatButton({
    required this.glyph,
    required this.label,
    required this.onStep,
  });

  final AppGlyph glyph;
  final String label;

  /// Null at the limit.
  final VoidCallback? onStep;

  @override
  State<_RepeatButton> createState() => _RepeatButtonState();
}

class _RepeatButtonState extends State<_RepeatButton> {
  static const _delay = Duration(milliseconds: 420);
  static const _interval = Duration(milliseconds: 90);

  Timer? _timer;
  bool _isPressed = false;

  void _press() {
    setState(() => _isPressed = true);
    widget.onStep?.call();
    _timer = Timer(_delay, () {
      _timer = Timer.periodic(_interval, (_) => widget.onStep?.call());
    });
  }

  void _release() {
    _timer?.cancel();
    setState(() => _isPressed = false);
  }

  /// A finger has already stepped on the way down. A keyboard or a screen
  /// reader only taps.
  void _tap() {
    if (!_isPressed) widget.onStep?.call();
    _release();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isEnabled = widget.onStep != null;
    return Semantics(
      button: true,
      enabled: isEnabled,
      label: widget.label,
      child: AnimatedScale(
        scale: _isPressed && !MediaQuery.disableAnimationsOf(context) ? .86 : 1,
        duration: const Duration(milliseconds: 200),
        curve: appEase,
        child: Material(
          color: _isPressed ? colors.selected : colors.raise,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          // Stays tappable at the limit: a disabled InkWell would drop the
          // press that is holding the timer.
          child: InkWell(
            onTapDown: (_) => _press(),
            onTapCancel: _release,
            onTap: _tap,
            child: SizedBox.square(
              dimension: 52,
              child: Center(
                child: Opacity(
                  opacity: isEnabled ? 1 : .32,
                  child: AppIcon(widget.glyph, color: colors.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
