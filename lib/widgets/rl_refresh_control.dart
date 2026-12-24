import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/theme/app_theme.dart';
import 'rl_reveal_header.dart';

/// Pull-to-refresh, painted in the app's own palette instead of the stock
/// Material/Cupertino spinner.
///
/// Built on [CupertinoSliverRefreshControl] rather than Material's
/// [RefreshIndicator]: the Cupertino control is the one Flutter primitive
/// whose `builder` hands back enough state — [RefreshIndicatorMode],
/// `pulledExtent` — to replace the visual entirely. `RefreshIndicator` only
/// exposes a `color`, which would still show Material's ring shape.
///
/// Sits as the **first sliver** in a `CustomScrollView`, which is where
/// Flutter expects the top-overscroll trigger to live — ahead of a floating
/// header, not behind it.
///
/// **The enclosing `CustomScrollView` must use overscroll-capable physics**
/// — `BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())`. This
/// control only grows in response to genuine overscroll past the top, and
/// the default physics on Android (`ClampingScrollPhysics`) never produces
/// any: a pull just clamps at zero and nothing happens. Without the explicit
/// override, pull-to-refresh silently does nothing on Android — it isn't a
/// visual bug, it never fires at all. iOS already bounces by default, so
/// this is only invisible there.
class RlRefreshControl extends StatelessWidget {
  const RlRefreshControl({
    required this.onRefresh,
    this.topInset = 0,
    super.key,
  });

  final Future<void> Function() onRefresh;

  /// Height of anything laid over the top of the list, such as
  /// [RlRevealHeader]'s controls. The arc is drawn this much lower so it opens
  /// beneath them; the list itself moves exactly as it would without it.
  final double topInset;

  @override
  Widget build(BuildContext context) {
    return CupertinoSliverRefreshControl(
      onRefresh: onRefresh,
      builder:
          (
            BuildContext context,
            RefreshIndicatorMode refreshState,
            double pulledExtent,
            double refreshTriggerPullDistance,
            double refreshIndicatorExtent,
          ) {
            return Transform.translate(
              offset: Offset(0, topInset),
              child: _RefreshArc(
                refreshState: refreshState,
                pulledExtent: pulledExtent,
                refreshTriggerPullDistance: refreshTriggerPullDistance,
              ),
            );
          },
    );
  }
}

class _RefreshArc extends StatefulWidget {
  const _RefreshArc({
    required this.refreshState,
    required this.pulledExtent,
    required this.refreshTriggerPullDistance,
  });

  final RefreshIndicatorMode refreshState;
  final double pulledExtent;
  final double refreshTriggerPullDistance;

  @override
  State<_RefreshArc> createState() => _RefreshArcState();
}

class _RefreshArcState extends State<_RefreshArc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  @override
  void initState() {
    super.initState();
    _syncSpin();
  }

  @override
  void didUpdateWidget(_RefreshArc oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  /// Spinning only while actually refreshing — a pull that never reaches the
  /// trigger distance and springs back must not leave a ticker running.
  void _syncSpin() {
    final bool shouldSpin = widget.refreshState == RefreshIndicatorMode.refresh;
    if (shouldSpin && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!shouldSpin && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool refreshing = widget.refreshState == RefreshIndicatorMode.refresh;
    final double pullProgress = widget.refreshTriggerPullDistance <= 0
        ? 0.0
        : (widget.pulledExtent / widget.refreshTriggerPullDistance).clamp(
            0.0,
            1.0,
          );

    return Center(
      child: SizedBox(
        height: 28,
        width: 28,
        child: AnimatedBuilder(
          animation: _spin,
          builder: (BuildContext context, Widget? child) {
            return CustomPaint(
              painter: _ArcPainter(
                color: palette.accent,
                // Null while refreshing: an indeterminate spin rather than a
                // pull fraction that has nothing left to measure against.
                pullProgress: refreshing ? null : pullProgress,
                rotation: _spin.value * 2 * math.pi,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({
    required this.color,
    required this.pullProgress,
    required this.rotation,
  });

  final Color color;
  final double? pullProgress;
  final double rotation;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final Rect rect = (Offset.zero & size).deflate(paint.strokeWidth);
    // Pulling draws a partial ring that grows to a full circle at the
    // trigger distance; refreshing draws a fixed three-quarter arc and spins
    // it — the universal "working on it" shape.
    final double sweep = pullProgress == null
        ? math.pi * 1.3
        : (2 * math.pi * pullProgress!).clamp(0.05, 2 * math.pi);
    final double start = -math.pi / 2 + rotation;

    canvas.drawArc(rect, start, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_ArcPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.pullProgress != pullProgress ||
      oldDelegate.rotation != rotation;
}
