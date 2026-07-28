import 'package:flutter/animation.dart';

/// The easing vocabulary.
///
/// Durations live in `AppSpacing`'s [AppDurations]; this is the other half of
/// the pair. Before it existed every animation picked `Curves.easeOut` by hand,
/// which is fine in isolation and inconsistent in aggregate — a sheet, a tab
/// indicator and a list row all decelerating differently is the kind of thing
/// you feel without being able to name.
///
/// Four curves, each with one job. Resist adding a fifth.
abstract final class AppCurves {
  /// Anything entering the screen or growing: list rows, sheets, fades in.
  /// Fast out of the gate, long settle — the shape almost every iOS
  /// transition uses, and the reason they read as unhurried rather than slow.
  static const Curve enter = Cubic(0.2, 0, 0, 1);

  /// Anything leaving. Deliberately quicker than [enter]: the user has already
  /// decided, and waiting on an exit animation is what makes a UI feel sticky.
  static const Curve exit = Cubic(0.4, 0, 1, 1);

  /// State changes on something already on screen — a value ticking over, a
  /// colour shifting, an indicator sliding.
  static const Curve standard = Curves.easeOutCubic;

  /// A touch of overshoot, for press-release and confirmations only. Used
  /// anywhere else it reads as bouncy, which this app is not.
  static const Curve settle = Curves.easeOutBack;
}
