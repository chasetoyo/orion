import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/color_safe_controller.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/shell/application/reported_user.dart';
import 'features/shell/application/screen_reporter.dart';
import 'features/shell/presentation/usage_consent_gate.dart';
import 'features/splash/splash_overlay.dart';
import 'l10n/generated/app_strings.dart';

/// The root widget.
///
/// Holds three things and nothing else: the two themes, the localization
/// delegates, and [AuthGate] as home, behind the one question
/// [UsageConsentGate] asks. All routing below this point is local to
/// a feature.
class OrionApp extends ConsumerWidget {
  const OrionApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool colorSafe = ref.watch(colorSafeProvider);
    ref.watch(reportedUserProvider);
    return MaterialApp(
      onGenerateTitle: (BuildContext context) => AppStrings.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(colorSafe: colorSafe),
      darkTheme: AppTheme.dark(colorSafe: colorSafe),
      themeMode: ref.watch(themeModeProvider),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      navigatorObservers: <NavigatorObserver>[
        ref.watch(screenReporterProvider),
      ],
      builder: _buildFrame,
      home: const UsageConsentGate(child: AuthGate()),
    );
  }

  /// What every route sits inside: the splash over the top, and the system font
  /// size, honoured within limits.
  ///
  /// Type below 0.85 stops being legible in a cradle at arm's length, and above
  /// 1.4 the fixed-height furniture — the 62pt tab bar, the stopwatch readout,
  /// the numeric columns that have to stay aligned — starts clipping rather
  /// than reflowing. Clamping is a compromise, but silently ignoring the
  /// setting or letting the timer screen break are both worse.
  static Widget _buildFrame(BuildContext context, Widget? child) {
    final MediaQueryData media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: media.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.4,
        ),
      ),
      // Most screens have no stock app bar to set this, and without it the
      // splash's light status icons would stay on over a light page.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).appBarTheme.systemOverlayStyle!,
        child: SplashOverlay(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
