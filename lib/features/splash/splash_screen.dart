import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/strings_context.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/rl_activity_dots.dart';
import '../../widgets/rl_backdrop.dart';
import '../../widgets/rl_logo.dart';

/// Shown while the auth state resolves.
///
/// Carbon rather than the active theme: this is the one screen that is the
/// product rather than a page of it, and it should look the same to everyone.
///
/// The mark draws itself — line first, then the belt, then the name out from
/// behind it — because a logo that assembles says "starting" without a progress
/// bar. The run is short enough that a session which resolves immediately shows
/// only its first frames, which is the intended behaviour: this is not a gate,
/// and nothing waits on it.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  /// Built once. [ThemeData] is expensive enough that rebuilding it on every
  /// animation frame would cost more than the animation does.
  static final ThemeData _carbon = AppTheme.carbon();

  /// The whole assembly, start to finish. The mark owns
  /// [AppDurations.splashHold] of it and the rest overlaps behind.
  static const Duration _run = Duration(milliseconds: 1400);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _run,
  );

  /// Where in the run the mark finishes drawing.
  static final double _markEnd =
      AppDurations.splashHold.inMilliseconds / _run.inMilliseconds;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduce Motion asks for no movement, not for no splash: the mark is shown
    // complete and the run never starts.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _carbon,
      // Carbon is near-black in either theme, so the status bar always wants
      // light icons — the app bar theme that would normally say so doesn't
      // apply to a screen with no app bar.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarBrightness: Brightness.dark,
        ),
        child: RlBackdrop(
          showLines: true,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (BuildContext context, Widget? child) {
                  return _SplashContents(progress: _controller.value);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashContents extends StatelessWidget {
  const _SplashContents({required this.progress});

  final double progress;

  /// The slice of the run a stage occupies, eased and clamped to 0–1.
  static double _stage(double progress, double from, double to) {
    return AppCurves.enter.transform(
      ((progress - from) / (to - from)).clamp(0.0, 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.xxxl,
        AppSpacing.gutter,
        AppSpacing.xxxl,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          const SizedBox.shrink(),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: RlWordmark(
              label: context.strings.appName,
              markSize: 96,
              markProgress: (progress / _SplashScreenState._markEnd).clamp(
                0.0,
                1.0,
              ),
              labelReveal: _stage(progress, 0.45, 0.85),
            ),
          ),
          Opacity(
            opacity: _stage(progress, 0.72, 1),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const RlActivityDots(),
                const SizedBox(width: AppSpacing.md),
                Text(
                  context.strings.splashStarting,
                  style: context.typography.bodySmall?.copyWith(
                    color: context.palette.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
