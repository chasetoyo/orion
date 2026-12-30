import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../widgets/rl_skeleton.dart';

extension FirstLoad<T> on AsyncValue<T> {
  /// Still on its way, with nothing to show meanwhile. Loaded and empty is a
  /// different answer: that one takes a card off the page.
  bool get isFirstLoad => isLoading && !hasValue && !hasError;
}

/// Holds a graph's place until the graph is ready, then fades it in.
///
/// The space is the finished graph's from the first frame, so nothing under it
/// moves. A graph that is ready on the first frame is simply there.
class LoadingGraph extends StatelessWidget {
  const LoadingGraph({
    required this.height,
    required this.child,
    this.width = double.infinity,
    super.key,
  });

  final double width;
  final double height;

  /// Null while it loads.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: AnimatedSwitcher(
        duration: AppDurations.standard,
        switchInCurve: AppCurves.enter,
        layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
          fit: StackFit.expand,
          children: <Widget>[...previous, ?current],
        ),
        child:
            child ??
            LateSkeleton(
              key: const ValueKey<String>('loading'),
              width: width,
              height: height,
            ),
      ),
    );
  }
}

/// An [RlSkeleton] that stays unseen for the first moment.
///
/// A saved session is read from the phone in a fraction of a second, and a grey
/// block for that long is a flash. Only a wait worth explaining shows it.
class LateSkeleton extends StatelessWidget {
  const LateSkeleton({required this.width, required this.height, super.key});

  final double width;
  final double height;

  static const Duration _shownAfter = Duration(milliseconds: 700);
  static const Curve _late = Interval(0.55, 1);

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: _shownAfter,
        curve: _late,
        builder: (BuildContext context, double shown, Widget? child) =>
            Opacity(opacity: shown, child: child),
        child: RlSkeleton(width: width, height: height),
      ),
    );
  }
}

/// Eases a card to a new height instead of jumping, for the cases nobody could
/// have known in advance: a card that turns out to have nothing to show.
class SettledSize extends StatelessWidget {
  const SettledSize({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: AppDurations.standard,
      curve: AppCurves.standard,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}

/// Fades [child] in when it arrives after the page did.
class FadeInLate extends StatelessWidget {
  const FadeInLate({required this.child, super.key});

  /// Null until it is known.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppDurations.standard,
      switchInCurve: AppCurves.enter,
      child: child ?? const SizedBox.shrink(),
    );
  }
}
