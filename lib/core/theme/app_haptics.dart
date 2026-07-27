import 'dart:async';

import 'package:flutter/services.dart';

/// Touch feedback, named by intent rather than by intensity.
///
/// Two reasons this exists instead of calling [HapticFeedback] directly. First,
/// call sites should say *what happened* — a selection changed, an action
/// committed — so the intensity stays a single decision rather than a per-widget
/// guess. Second, haptics are the easiest thing in an app to overdo: buzzing on
/// every tap is worse than none at all, so there are deliberately only three
/// levels here and scrolling past a list row is not one of them.
///
/// Every call is fire-and-forget. A device without a taptic engine, or with
/// system haptics switched off, silently does nothing — never await these and
/// never branch on them.
abstract final class AppHaptics {
  /// Something became selected: a tab, a picker row, a filter chip. The
  /// lightest tick available, and the only one used during a drag.
  static void selection() => unawaited(HapticFeedback.selectionClick());

  /// A discrete action committed: a button press, a sheet confirmed. Slightly
  /// more body than [selection] so a commit is distinguishable from a browse.
  static void action() => unawaited(HapticFeedback.lightImpact());

  /// Something happened that the user did not initiate and would want to feel
  /// without looking — a lap completing, a session best. Reserved for the lap
  /// timer, where eyes are on the road rather than the screen.
  static void event() => unawaited(HapticFeedback.mediumImpact());
}
