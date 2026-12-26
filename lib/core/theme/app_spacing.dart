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

  /// Above a section label that opens a new group of rows: enough air that
  /// the label reads as belonging to the group below, not the one above.
  static const double section = 26;

  /// Horizontal inset for cards and rows — anything with a surface of its
  /// own.
  static const double gutter = 16;

  /// Horizontal inset for bare type on the canvas — headings, captions. Four
  /// points deeper than [gutter] so a heading lines up with the *text* inside
  /// the cards beneath it rather than with their edges.
  static const double page = 20;

  /// The widest a column of reading content is allowed to get, regardless of
  /// how much width the device offers. A tablet or an unfolded phone that lets
  /// a settings row stretch the full 1000px puts its label and its value so far
  /// apart they stop reading as one row.
  ///
  /// Full-bleed content — the stopwatch, maps, track layouts — deliberately
  /// ignores this and uses everything it is given.
  static const double readableWidth = 560;
}

/// Width classes. Only two, because the app ships phone-first and the only
/// question worth asking is whether there is more room than a phone has.
abstract final class AppBreakpoints {
  /// Above this, treat the layout as roomy: constrain reading columns, and let
  /// side-by-side arrangements come out of their single-column stack.
  static const double expanded = 640;

  static bool isExpanded(double width) => width >= expanded;
}

/// Corner radii. Squared-off rather than pill-shaped — closer to instrument
/// panels than to a stock Material app.
abstract final class AppRadii {
  /// Just enough to take the point off a painted mark — a signal bar, a
  /// tick. Below the scale proper, because nothing that holds content is
  /// this square.
  static const double xs = 2;

  static const double sm = 6;
  static const double md = 10;
  static const double lg = 14;
  static const double xl = 20;

  /// The one radius above [xl], for a card that holds a whole group of
  /// readouts rather than a single fact. Big enough that the card reads as a
  /// panel the figures sit inside; anything this round that only held one row
  /// would look like a pill that failed to close.
  static const double xxl = 26;

  static const double sheet = 24;

  /// Fully rounded. Only for chips: a pill reads as a token you pick up rather
  /// than a box, which is what a filter is. Anything that holds content keeps
  /// its corners.
  static const double pill = 999;
}

/// Motion durations. Short and mechanical. Pair them with `AppCurves`.
abstract final class AppDurations {
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration quick = Duration(milliseconds: 200);
  static const Duration standard = Duration(milliseconds: 320);

  /// Content arriving for the first time — a list settling in, a screen's
  /// first paint. Long enough to read as deliberate, short enough that a
  /// driver checking a lap time never waits on it.
  static const Duration entrance = Duration(milliseconds: 420);

  /// Delay added per item in a staggered list. Kept small deliberately: at
  /// more than about 40ms a ten-row list takes longer to arrive than it takes
  /// to read.
  static const Duration stagger = Duration(milliseconds: 32);

  /// The most any staggered list may delay its last visible row, no matter how
  /// many rows there are. Without a ceiling, row 30 animates in a second after
  /// row 1 and the screen feels broken.
  static const Duration staggerCeiling = Duration(milliseconds: 220);

  /// The splash: the logo assembling, one lap of the light while something is
  /// still loading, and the app opening through the mark. The first and last
  /// are waited on at every cold start, so together they stay near two seconds.
  static const Duration splashAssemble = Duration(milliseconds: 1600);
  static const Duration splashLap = Duration(milliseconds: 1200);
  static const Duration splashOpen = Duration(milliseconds: 480);
}
