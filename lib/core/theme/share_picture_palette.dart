import 'package:flutter/widgets.dart';

import 'app_colors.dart';

/// The colours of a picture a driver sends to other people.
///
/// Fixed, not resolved through [AppPalette]: whoever receives the picture has
/// a theme of their own, so the driver picks its look rather than the app.
enum SharePicturePalette {
  dark(
    background: AppColors.asphalt900,
    ink: AppColors.mist050,
    inkMuted: AppColors.mist400,
    line: AppColors.azureBright,
    faster: AppColors.deltaFaster,
    hairline: AppColors.asphalt650,
  ),
  blue(
    background: AppColors.pictureBlue,
    ink: AppColors.white,
    inkMuted: AppColors.pictureBlueInkMuted,
    line: AppColors.white,
    faster: AppColors.pictureBlueFaster,
    hairline: AppColors.pictureBlueHairline,
  ),
  light(
    background: AppColors.pictureLight,
    ink: AppColors.asphalt900,
    inkMuted: AppColors.pictureLightInkMuted,
    line: AppColors.pictureLightLine,
    faster: AppColors.pictureLightFaster,
    hairline: AppColors.pictureLightHairline,
  );

  const SharePicturePalette({
    required this.background,
    required this.ink,
    required this.inkMuted,
    required this.line,
    required this.faster,
    required this.hairline,
  });

  final Color background;
  final Color ink;
  final Color inkMuted;

  /// The track or route.
  final Color line;

  /// The gap to a beaten best.
  final Color faster;
  final Color hairline;
}
