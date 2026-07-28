import 'package:flutter/material.dart';

import '../../core/localization/strings_context.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/rl_backdrop.dart';
import '../../widgets/rl_logo.dart';

/// Shown while the auth state resolves.
///
/// One mark, one line of type, one fade. No progress bar, no animation loop —
/// it is usually on screen for well under a second and should not draw
/// attention to itself.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RlBackdrop(
      showLines: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: AppDurations.standard,
            curve: Curves.easeOut,
            builder: (BuildContext context, double t, Widget? child) {
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * 8),
                  child: child,
                ),
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                RlWordmark(label: context.strings.appName, markSize: 40),
                const SizedBox(height: AppSpacing.md),
                Text(
                  context.strings.appTagline,
                  style: context.typography.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
