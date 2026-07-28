import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Gradients are deliberately restrained: two stops, low contrast, one hue
/// family. No multi-colour washes.
abstract final class AppGradients {
  /// Full-page backdrop — a barely-there vertical fade from the canvas colour
  /// into a slightly warmer tone. Reads as depth, not decoration.
  static LinearGradient canvas(AppPalette palette) {
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color.alphaBlend(
          palette.accent.withValues(alpha: 0.05),
          palette.canvas,
        ),
        palette.canvas,
      ],
    );
  }

  /// Primary call-to-action fill.
  static LinearGradient accent(AppPalette palette) {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: palette.isDark
          ? const <Color>[AppColors.emberBright, AppColors.ember]
          : const <Color>[AppColors.ember, AppColors.emberDeep],
    );
  }

  /// Fade applied under the tab bar so content scrolls out of view rather than
  /// being clipped by a hard edge.
  static LinearGradient scrim(AppPalette palette) {
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[palette.canvas.withValues(alpha: 0), palette.canvas],
    );
  }
}
