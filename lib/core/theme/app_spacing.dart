/// A 4pt spacing scale. Layout code uses these instead of loose numbers so
/// rhythm stays consistent across screens.
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Horizontal page inset used by every screen body.
  static const double gutter = 20;
}

/// Corner radii. Squared-off rather than pill-shaped — closer to instrument
/// panels than to a stock Material app.
abstract final class AppRadii {
  static const double sm = 6;
  static const double md = 10;
  static const double lg = 14;
  static const double xl = 20;
  static const double sheet = 24;
}

/// Motion durations. Short and mechanical.
abstract final class AppDurations {
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration quick = Duration(milliseconds: 200);
  static const Duration standard = Duration(milliseconds: 320);
  static const Duration splashHold = Duration(milliseconds: 900);
}
