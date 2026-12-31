import 'package:flutter/services.dart';

/// The moments worth feeling. Kept short on purpose: a phone that buzzes at
/// everything says nothing.
enum HapticMoment {
  holdStarts,
  holdEnds,
  setBegins,
  workoutComplete,
  stopQuestionOpens,
  nextAccepted,
  selection,
}

final class Haptics {
  const Haptics({required this._isEnabled});

  final bool Function() _isEnabled;

  void play(HapticMoment moment) {
    if (!_isEnabled()) return;
    switch (moment) {
      case HapticMoment.holdStarts:
        HapticFeedback.mediumImpact();
      case HapticMoment.holdEnds:
        HapticFeedback.heavyImpact();
      case HapticMoment.setBegins:
      case HapticMoment.stopQuestionOpens:
      case HapticMoment.nextAccepted:
        HapticFeedback.lightImpact();
      case HapticMoment.workoutComplete:
        HapticFeedback.successNotification();
      case HapticMoment.selection:
        HapticFeedback.selectionClick();
    }
  }
}
