import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/color_safe_controller.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'l10n/generated/app_strings.dart';
import 'services/glass/glass_providers.dart';
import 'services/glass/native_glass.dart';
import 'widgets/rl_glass.dart';

/// The root widget.
///
/// Holds three things and nothing else: the two themes, the localization
/// delegates, and [AuthGate] as home. All routing below this point is local to
/// a feature.
class OrionApp extends ConsumerWidget {
  const OrionApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool colorSafe = ref.watch(colorSafeProvider);
    final NativeGlass glass = ref.watch(nativeGlassProvider);
    return MaterialApp(
      onGenerateTitle: (BuildContext context) => AppStrings.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(colorSafe: colorSafe),
      darkTheme: AppTheme.dark(colorSafe: colorSafe),
      themeMode: ref.watch(themeModeProvider),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      // Above the navigator, so pushed screens find it too.
      builder: (BuildContext context, Widget? child) => RlGlassScope(
        native: glass,
        child: _applyTextScaleBounds(context, child),
      ),
      home: const AuthGate(),
    );
  }

  /// Honours the system font size, within limits.
  ///
  /// Type below 0.85 stops being legible in a cradle at arm's length, and above
  /// 1.4 the fixed-height furniture — the 62pt tab bar, the stopwatch readout,
  /// the numeric columns that have to stay aligned — starts clipping rather
  /// than reflowing. Clamping is a compromise, but silently ignoring the
  /// setting or letting the timer screen break are both worse.
  static Widget _applyTextScaleBounds(BuildContext context, Widget? child) {
    final MediaQueryData media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: media.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.4,
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }
}
