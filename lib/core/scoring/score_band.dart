import '../../l10n/generated/app_strings.dart';

/// The one rule that turns a score into the figure and the word a driver sees.
///
/// The server sends 0–10 decimals. They are shown as whole numbers out of 100,
/// rounded once, and the band is chosen from that rounded figure, so the number
/// and the word can never disagree: 84.6 reads 85 and is Excellent, never Good.
abstract final class ScoreScale {
  /// The figure on screen: the server's 0–10 value times ten, rounded.
  static int shown(double score) => (score * 10).round();

  static ScoreBand bandOf(double score) => ScoreBand.ofShown(shown(score));
}

enum ScoreBand {
  excellent(85),
  good(70),
  fair(50),
  needsWork(0);

  const ScoreBand(this.floor);

  /// The lowest shown figure in this band.
  final int floor;

  /// Bands are declared best first, so the first whose floor is met wins.
  static ScoreBand ofShown(int shown) => values.firstWhere(
    (ScoreBand band) => shown >= band.floor,
    orElse: () => needsWork,
  );

  String label(AppStrings strings) => switch (this) {
    excellent => strings.scoreBandExcellent,
    good => strings.scoreBandGood,
    fair => strings.scoreBandFair,
    needsWork => strings.scoreBandNeedsWork,
  };
}
