import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';

/// Fades and lifts its child into place once, when it first mounts.
///
/// Pass [index] for rows in a list and each one starts a beat after the last,
/// which is what stops a screenful of content from appearing as a single slab.
/// The delay is capped by [AppDurations.staggerCeiling], so a long list still
/// finishes arriving promptly.
///
/// Implemented with [TweenAnimationBuilder] and an [Interval] rather than a
/// controller and a timer: the delay becomes part of the curve, so there is
/// nothing to dispose and nothing to leak if the row is scrolled away
/// mid-animation.
///
/// One known limit: a row recycled out of a lazy list and scrolled back into
/// view is a fresh mount and animates again. In practice the default
/// `cacheExtent` means it has usually already finished before it is visible; if
/// that ever becomes noticeable, the fix is to hoist the animation to the list
/// rather than to add bookkeeping here.
class RlEntrance extends StatelessWidget {
  const RlEntrance({
    required this.child,
    this.index = 0,
    this.lift = 10,
    super.key,
  });

  final Widget child;

  /// Position in a staggered group. Zero — the default — starts immediately.
  final int index;

  /// How far the child travels upward on the way in. Small on purpose: this
  /// should register as content settling, not as a slide transition.
  final double lift;

  @override
  Widget build(BuildContext context) {
    // Reduce Motion is a system-level request to stop moving things. Honour it
    // literally — no fade, no travel — rather than shortening the duration.
    if (MediaQuery.disableAnimationsOf(context)) return child;

    final Duration delay = Duration(
      microseconds: math.min(
        AppDurations.stagger.inMicroseconds * index,
        AppDurations.staggerCeiling.inMicroseconds,
      ),
    );
    final Duration total = AppDurations.entrance + delay;
    final double start = delay.inMicroseconds / total.inMicroseconds;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: AppCurves.enter),
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * lift),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Cross-fades between states of the same region — loading to loaded, empty to
/// populated, one filter's results to another's.
///
/// [AnimatedSwitcher] with the app's curves and a whisper of scale, so a
/// screen resolving its data reads as a change of state rather than a repaint.
/// Give each state a distinct [ValueKey] or nothing will animate.
class RlSwap extends StatelessWidget {
  const RlSwap({
    required this.child,
    this.alignment = Alignment.topCenter,
    super.key,
  });

  final Widget child;

  /// Where the outgoing and incoming children line up while both are present.
  /// Top-centre suits scrolling content, where a size change should not drag
  /// the whole region vertically.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return AnimatedSwitcher(
      duration: AppDurations.quick,
      switchInCurve: AppCurves.enter,
      switchOutCurve: AppCurves.exit,
      layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
        alignment: alignment,
        children: <Widget>[...previous, if (current != null) current],
      ),
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1).animate(animation),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
