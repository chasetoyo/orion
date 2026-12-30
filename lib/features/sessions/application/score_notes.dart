/// Short figures the score pages and the tiles that open them both show.
abstract final class ScoreNotes {
  /// Milliseconds as signed seconds with a true minus sign: "+0.35", "−0.96".
  /// The sign is kept on a tie so a zero doesn't read as missing.
  static String signedSeconds(int milliseconds) {
    final String sign = milliseconds < 0 ? '−' : '+';
    return '$sign${(milliseconds.abs() / 1000).toStringAsFixed(2)}';
  }

  /// One standard deviation either side: "±0.93".
  static String spread(double milliseconds) =>
      '±${(milliseconds / 1000).toStringAsFixed(2)}';

  /// [ms] less [other], each first cut to the hundredths a lap time is shown
  /// in. A driver who subtracts the two times on screen gets this figure.
  static int gapMs(int ms, int other) => (ms ~/ 10 - other ~/ 10) * 10;
}
