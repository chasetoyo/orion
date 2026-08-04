import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Gradients are deliberately restrained: two stops, low contrast, one hue
/// family. No multi-colour washes.
abstract final class AppGradients {
  /// Full-page backdrop — a vertical fade from the canvas colour into a faint
  /// cerulean cast at the top. Depth, not decoration.
  ///
  /// This is where the pastel end of the brand ramp lands: the accent itself
  /// has to stay dark enough to read as text on the light canvas, so the cast
  /// comes from washing that same hue back over the neutral at low alpha.
  ///
  /// **Split by brightness, because the same alpha does not do the same job.**
  /// On the near-black canvas the wash is a lift out of flat black and is worth
  /// having at strength. On the light canvas, 7% over near-white was strong
  /// enough that the gradient itself became the thing you noticed — a blue-
  /// white page with a visible band across the top rather than a neutral one
  /// with a hint of depth. Cut to a third, it does what it was for: you see it
  /// once and then stop seeing it.
  static LinearGradient canvas(AppPalette palette) {
    final double wash = palette.isDark ? 0.07 : 0.022;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color.alphaBlend(
          palette.accent.withValues(alpha: wash),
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
          ? const <Color>[AppColors.azureBright, AppColors.azureSky]
          : const <Color>[AppColors.azure, AppColors.azureDeep],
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
