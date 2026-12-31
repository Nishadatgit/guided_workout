import 'package:material_ui/material_ui.dart';

/// How one thing takes another's place. Offsets are in heights of the child.
@immutable
final class SwapMotion {
  const SwapMotion({
    required this.enter,
    required this.exit,
    this.enterDelay = Duration.zero,
    this.curve = const Cubic(.16, 1, .3, 1),
    this.exitCurve = const Cubic(.16, 1, .3, 1),
    this.enterOffset = 0,
    this.exitOffset = 0,
    this.enterScale = 1,
    this.exitScale = 1,
  });

  /// A digit of a count. The old one is all but gone before the new one shows
  /// and neither moves far, because at this size two half-faded digits crossing
  /// read as a smudge.
  static const digit = SwapMotion(
    enter: Duration(milliseconds: 300),
    enterDelay: Duration(milliseconds: 80),
    exit: Duration(milliseconds: 110),
    curve: Cubic(.22, 1, .36, 1),
    exitCurve: Curves.easeIn,
    enterOffset: .09,
    exitOffset: -.1,
  );

  /// A whole number or symbol, when digits cannot be matched up.
  static const face = SwapMotion(
    enter: Duration(milliseconds: 360),
    exit: Duration(milliseconds: 110),
    enterScale: .94,
    exitScale: 1.04,
  );

  static const word = SwapMotion(
    enter: Duration(milliseconds: 340),
    exit: Duration(milliseconds: 180),
    enterOffset: .45,
    exitOffset: -.45,
  );

  /// A value nudged up (1) or down (-1) by a stepper.
  static SwapMotion nudge(int direction) => SwapMotion(
    enter: const Duration(milliseconds: 220),
    exit: const Duration(milliseconds: 90),
    enterOffset: .6 * direction,
  );

  final Duration enter;

  /// How long the new child waits, unseen, while the old one leaves.
  final Duration enterDelay;
  final Duration exit;
  final Curve curve;
  final Curve exitCurve;
  final double enterOffset;
  final double exitOffset;
  final double enterScale;
  final double exitScale;

  Duration get _total => enterDelay + enter;
}

/// Shows [child], and animates to the next one only when [id] changes. A new
/// child with the same id simply replaces the old, without moving.
///
/// Only opacity and transforms change per frame. An interrupted swap carries
/// on from wherever the leaving child had got to.
class Swap extends StatefulWidget {
  const Swap({
    super.key,
    required this.id,
    required this.motion,
    required this.child,
  });

  final Object id;
  final SwapMotion motion;
  final Widget child;

  @override
  State<Swap> createState() => _SwapState();
}

typedef _Pose = ({double opacity, double offset, double scale});

class _SwapState extends State<Swap> with SingleTickerProviderStateMixin {
  static const _Pose _atRest = (opacity: 1, offset: 0, scale: 1);

  late final _controller = AnimationController(
    vsync: this,
    duration: widget.motion._total,
    value: 1,
  )..addStatusListener(_onStatus);

  Widget? _leaving;
  int _generation = 0;
  int _leavingGeneration = 0;
  _Pose _leavingFrom = _atRest;

  @override
  void didUpdateWidget(Swap old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _generation++;
    if (MediaQuery.disableAnimationsOf(context)) {
      _leaving = null;
      _controller.value = 1;
      return;
    }
    final arriving = _entering(old.motion);
    if (_leaving != null && arriving.opacity == 0) {
      // Cut short before the last child ever showed, so the one before it is
      // still the one to see off.
      _leavingFrom = _exiting(old.motion);
    } else {
      _leavingFrom = arriving;
      _leaving = old.child;
      _leavingGeneration = _generation - 1;
    }
    _controller
      ..duration = widget.motion._total
      ..forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status.isCompleted && _leaving != null) {
      setState(() => _leaving = null);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// How much of [length] has passed, starting [delay] into the swap.
  double _portion(SwapMotion motion, Duration delay, Duration length) {
    final elapsed = _controller.value * motion._total.inMicroseconds;
    return ((elapsed - delay.inMicroseconds) / length.inMicroseconds).clamp(
      0,
      1,
    );
  }

  _Pose _entering(SwapMotion motion) {
    final t = motion.curve.transform(
      _portion(motion, motion.enterDelay, motion.enter),
    );
    return (
      opacity: t.clamp(0, 1),
      offset: motion.enterOffset * (1 - t),
      scale: motion.enterScale + (1 - motion.enterScale) * t,
    );
  }

  _Pose _exiting(SwapMotion motion) {
    final t = motion.exitCurve.transform(
      _portion(motion, Duration.zero, motion.exit),
    );
    double mix(double from, double to) => from + (to - from) * t;
    return (
      opacity: mix(_leavingFrom.opacity, 0).clamp(0, 1),
      offset: mix(_leavingFrom.offset, motion.exitOffset),
      scale: mix(_leavingFrom.scale, motion.exitScale),
    );
  }

  Widget _posed(int generation, _Pose Function() pose, Widget child) =>
      ExcludeSemantics(
        key: ValueKey(generation),
        excluding: generation != _generation,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final now = pose();
            return FractionalTranslation(
              translation: Offset(0, now.offset),
              child: Transform.scale(
                scale: now.scale,
                child: Opacity(opacity: now.opacity, child: child),
              ),
            );
          },
          child: RepaintBoundary(child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final leaving = _leaving;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // The keys let the leaving child keep its state, and give the new one a
        // fresh start instead of the old one's.
        if (leaving != null)
          _posed(_leavingGeneration, () => _exiting(widget.motion), leaving),
        _posed(_generation, () => _entering(widget.motion), widget.child),
      ],
    );
  }
}
