import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// A placeholder holding the space of content that hasn't arrived.
///
/// Use it where the alternative is rendering a fallback that *looks like data*
/// — a name, a count, an address. A placeholder that is obviously not a value
/// costs the reader nothing; a wrong value they then watch change reads as a
/// glitch, and teaches them not to trust the number the second time.
///
/// **Deliberately static, with no shimmer.** A repeating animation schedules
/// frames for as long as a request is in flight and makes `pumpAndSettle` hang
/// in any test that catches the loading state — a trap already paid for once in
/// a pulsing status dot. A flat muted block says "not here yet" perfectly well.
class RlSkeleton extends StatelessWidget {
  const RlSkeleton({
    required this.width,
    required this.height,
    this.shape = BoxShape.rectangle,
    super.key,
  });

  /// A disc, for the space an avatar will occupy.
  const RlSkeleton.circle({required double diameter, Key? key})
    : this(width: diameter, height: diameter, shape: BoxShape.circle, key: key);

  final double width;
  final double height;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.palette.ink.withValues(alpha: 0.08),
          shape: shape,
          borderRadius: shape == BoxShape.circle
              ? null
              : const BorderRadius.all(Radius.circular(AppRadii.sm)),
        ),
      ),
    );
  }
}
