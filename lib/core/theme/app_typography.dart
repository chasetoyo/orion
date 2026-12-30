import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// The type scale.
///
/// No bundled font files — the platform UI font is used, tuned with tight
/// tracking and heavy weights so headings read as engineered rather than
/// default. Numeric readouts use tabular figures so lap times don't jitter as
/// digits change.
abstract final class AppTypography {
  static const String _numericFallback = 'monospace';

  static TextTheme textTheme(AppPalette palette) {
    final Color ink = palette.ink;
    final Color muted = palette.inkMuted;

    return TextTheme(
      // Display — splash wordmark, full-screen lap timer.
      displayLarge: TextStyle(
        fontSize: 56,
        height: 1.0,
        fontWeight: FontWeight.w800,
        letterSpacing: -2,
        color: ink,
      ),
      displayMedium: TextStyle(
        fontSize: 40,
        height: 1.05,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.4,
        color: ink,
      ),

      // Headlines — screen titles.
      headlineLarge: TextStyle(
        fontSize: 28,
        height: 1.1,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
        color: ink,
      ),
      // A hero name — the track or session a whole screen is about.
      headlineMedium: TextStyle(
        fontSize: 24,
        height: 1.15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: ink,
      ),

      // Titles — section headings, empty-state headings, card headings.
      titleLarge: TextStyle(
        fontSize: 20,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: ink,
      ),

      // Body.
      bodyLarge: TextStyle(fontSize: 16, height: 1.4, color: ink),
      bodyMedium: TextStyle(fontSize: 15, height: 1.45, color: muted),
      bodySmall: TextStyle(fontSize: 13, height: 1.35, color: muted),

      // Labels — buttons, tabs, chips.
      labelLarge: TextStyle(
        fontSize: 15,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      // Section labels over a group — "September 2026", "Demographics".
      labelMedium: TextStyle(
        fontSize: 14,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: muted,
      ),
      // Small print under a chart or a field.
      labelSmall: TextStyle(
        fontSize: 13,
        height: 1.3,
        fontWeight: FontWeight.w400,
        color: palette.inkMuted,
      ),
    );
  }

  /// Telemetry readouts — lap times, deltas, speeds. Tabular figures keep the
  /// glyph width fixed so the value doesn't shift while it counts.
  static TextStyle numeric({
    required double size,
    required Color color,
    FontWeight weight = FontWeight.w700,
  }) {
    return TextStyle(
      fontSize: size,
      height: 1.0,
      fontWeight: weight,
      letterSpacing: -0.5,
      color: color,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      fontFamilyFallback: const <String>[_numericFallback],
    );
  }

  /// [numeric] over the surrounding text's own family.
  ///
  /// For a figure inside a `Text.rich` or a `TextPainter`. A lone `Text`
  /// inherits the family, but a nested span that names only a fallback is
  /// drawn in the fallback.
  static TextStyle numericIn(
    BuildContext context, {
    required double size,
    required Color color,
    FontWeight weight = FontWeight.w700,
  }) => DefaultTextStyle.of(
    context,
  ).style.merge(numeric(size: size, color: color, weight: weight));
}
