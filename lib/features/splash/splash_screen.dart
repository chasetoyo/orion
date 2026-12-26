import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/strings_context.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/rl_logo.dart';

/// The logo, assembled once at launch, then opened to show the app.
///
/// A star runs one lap, leaving the ring behind it, and the app arrives through
/// the middle. If [ready] is late it keeps lapping, which is the only loading
/// indicator there is.
///
/// Carbon rather than the active theme: this is the one screen that is the
/// product rather than a page of it. It is also the colour of both native
/// launch screens, so the handover from them can't be seen.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    required this.ready,
    required this.onFinished,
    super.key,
  });

  /// Whether there is an app to open onto yet.
  final bool ready;

  /// Called once, when nothing of the splash is left on screen.
  final VoidCallback onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  /// Built once. [ThemeData] is expensive enough that rebuilding it on every
  /// animation frame would cost more than the animation does.
  static final ThemeData _carbon = AppTheme.carbon();

  final GlobalKey _markKey = GlobalKey();

  late final AnimationController _assemble = AnimationController(
    vsync: this,
    duration: AppDurations.splashAssemble,
  )..addStatusListener(_onAssembled);

  late final AnimationController _lap = AnimationController(
    vsync: this,
    duration: AppDurations.splashLap,
  );

  late final AnimationController _open = AnimationController(
    vsync: this,
    duration: AppDurations.splashOpen,
  )..addStatusListener(_onOpened);

  /// The clear middle of the mark on screen, measured as the opening starts.
  /// Null under Reduce Motion, where the splash fades instead.
  ({Offset center, double radius})? _aperture;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Reduce Motion asks for no movement, not for no splash: the mark is shown
    // complete, and only for as long as there is something to wait for.
    if (MediaQuery.disableAnimationsOf(context)) {
      _assemble.value = 1;
    } else {
      _assemble.forward();
    }
  }

  @override
  void didUpdateWidget(SplashScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready && _assemble.isCompleted) _startOpening();
  }

  @override
  void dispose() {
    _assemble.dispose();
    _lap.dispose();
    _open.dispose();
    super.dispose();
  }

  void _onAssembled(AnimationStatus status) {
    if (!status.isCompleted) return;
    if (widget.ready) {
      _startOpening();
    } else if (!MediaQuery.disableAnimationsOf(context)) {
      _lap.repeat();
    }
  }

  void _onOpened(AnimationStatus status) {
    if (!status.isCompleted) return;
    _lap.stop();
    widget.onFinished();
  }

  void _startOpening() {
    if (_open.value > 0 || _open.isAnimating) return;
    if (!MediaQuery.disableAnimationsOf(context)) {
      final RenderBox mark =
          _markKey.currentContext!.findRenderObject()! as RenderBox;
      final RenderObject splash = context.findRenderObject()!;
      final Offset middle = mark.size.center(Offset.zero);
      final Offset edge =
          middle + Offset(mark.size.width * RlLogoMark.innerRadius, 0);
      final Offset center = mark.localToGlobal(middle, ancestor: splash);
      _aperture = (
        center: center,
        radius: (mark.localToGlobal(edge, ancestor: splash) - center).distance,
      );
    }
    _open.forward();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _carbon,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        // Carbon is near-black in either theme, so the status bar always wants
        // light icons.
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarBrightness: Brightness.dark,
        ),
        // The app is live underneath, and a screen reader shouldn't be reading
        // out a page nobody can see.
        child: BlockSemantics(
          child: AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[_assemble, _lap, _open]),
            builder: (BuildContext context, Widget? child) => _SplashFrame(
              markKey: _markKey,
              assembled: _assemble.value,
              turn: RlLogoMark.lapCurve.transform(_lap.value),
              opened: _open.value,
              aperture: _aperture,
            ),
          ),
        ),
      ),
    );
  }
}

/// One frame of the splash.
class _SplashFrame extends StatelessWidget {
  const _SplashFrame({
    required this.markKey,
    required this.assembled,
    required this.turn,
    required this.opened,
    required this.aperture,
  });

  final Key markKey;
  final double assembled;
  final double turn;
  final double opened;
  final ({Offset center, double radius})? aperture;

  static const double _markSize = 132;

  /// The mark has the run to itself until here. The name follows, and is home
  /// before the end so the finished lockup is held for a moment.
  static const double _markEnd = 0.85;
  static const Interval _name = Interval(0.58, 0.88, curve: AppCurves.enter);

  /// The lockup is gone well before the opening is over, so what crosses the
  /// screen is an edge and not a band of blue.
  static const Interval _lockupExit = Interval(0, 0.6);

  /// How long the hole takes to fill the ring, after which the two travel
  /// together.
  static const Interval _holeOpens = Interval(
    0,
    0.45,
    curve: AppCurves.standard,
  );

  @override
  Widget build(BuildContext context) {
    final Widget lockup = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: RlWordmark(
            label: context.strings.appName,
            markKey: markKey,
            markSize: _markSize,
            markProgress: (assembled / _markEnd).clamp(0.0, 1.0),
            turn: turn,
            labelReveal: _name.transform(assembled),
          ),
        ),
      ),
    );

    final ({Offset center, double radius})? hole = aperture;
    if (hole == null) {
      return Opacity(
        opacity: 1 - opened,
        child: Material(color: context.palette.canvas, child: lockup),
      );
    }

    // Far enough that the hole clears whichever corner is furthest from it.
    final Size screen = MediaQuery.sizeOf(context);
    final double reach = screen.longestSide + screen.shortestSide;
    final double scale =
        1 +
        (reach / hole.radius - 1) * AppCurves.exit.transform(opened) * opened;

    return ClipPath(
      clipper: _ApertureClipper(
        center: hole.center,
        radius: hole.radius * scale * _holeOpens.transform(opened),
      ),
      child: Material(
        color: context.palette.canvas,
        child: Opacity(
          opacity: 1 - _lockupExit.transform(opened),
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.topLeft,
            origin: hole.center,
            child: lockup,
          ),
        ),
      ),
    );
  }
}

/// Everything except a circle.
class _ApertureClipper extends CustomClipper<Path> {
  const _ApertureClipper({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addOval(Rect.fromCircle(center: center, radius: radius));

  @override
  bool shouldReclip(_ApertureClipper oldClipper) =>
      oldClipper.center != center || oldClipper.radius != radius;
}
