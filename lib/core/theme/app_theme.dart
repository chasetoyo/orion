import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

// Anything that reads `context.palette` needs the type it returns, so the two
// travel together.
export 'app_colors.dart' show AppColors, AppPalette;

/// Builds the light and dark [ThemeData].
///
/// Material components are deliberately stripped back — elevation, tints and
/// ripples are turned down so the custom widgets in `lib/widgets` define the
/// look rather than inheriting Material's.
abstract final class AppTheme {
  static ThemeData light({bool colorSafe = false}) =>
      _build(AppPalette.light(colorSafe: colorSafe));

  static ThemeData dark({bool colorSafe = false}) =>
      _build(AppPalette.dark(colorSafe: colorSafe));

  /// The splash's own theme. Not offered to the user — see [AppPalette.carbon].
  static ThemeData carbon({bool colorSafe = false}) =>
      _build(AppPalette.carbon(colorSafe: colorSafe));

  static ThemeData _build(AppPalette palette) {
    final TextTheme textTheme = AppTypography.textTheme(palette);
    final ColorScheme scheme =
        ColorScheme.fromSeed(
          seedColor: palette.accent,
          brightness: palette.brightness,
        ).copyWith(
          primary: palette.accent,
          onPrimary: palette.onAccent,
          surface: palette.surface,
          onSurface: palette.ink,
          error: palette.danger,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: palette.canvas,
      canvasColor: palette.canvas,
      dividerColor: palette.hairline,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[palette],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: palette.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: palette.isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(
            right: Radius.circular(AppRadii.sheet),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.hairline,
        space: 1,
        thickness: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: palette.canvas),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadii.xl)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.accent,
        linearTrackColor: palette.hairline,
        circularTrackColor: palette.hairline,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.accent,
        selectionColor: palette.accent.withValues(alpha: 0.24),
        selectionHandleColor: palette.accent,
      ),
    );
  }
}

/// `Theme.of(context).palette` reads better at call sites than digging through
/// `extension<AppPalette>()` every time.
extension AppThemeX on ThemeData {
  AppPalette get palette => extension<AppPalette>() ?? AppPalette.light();
}

extension AppThemeContextX on BuildContext {
  AppPalette get palette => Theme.of(this).palette;

  TextTheme get typography => Theme.of(this).textTheme;
}
