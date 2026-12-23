import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';
import 'score_facts.dart';

/// The one sentence under a score — "±1.14s around 1:41.92" — shared by the
/// score list and the drilldown each row opens, so the two never word the same
/// figure differently.
abstract final class ScoreNotes {
  /// Null when the facts the sentence needs aren't there; the caller then
  /// shows the score without a caption rather than a half-empty one.
  static String? of(
    AppStrings strings,
    SessionScore score,
    StoredSessionSummary summary,
    ScoreFacts facts,
  ) {
    switch (score) {
      case SessionScore.pace:
        final double? off = ScoreFacts.offReference(
          summary.bestLapMs,
          summary.paceReferenceMs,
        );
        if (off == null) return null;
        final String percent = _percent(off.abs());
        return off >= 0
            ? strings.scoreNotePaceOff(percent)
            : strings.scoreNotePaceUnder(percent);
      case SessionScore.consistency:
        final double? spread = facts.spreadMs;
        final double? mean = facts.meanMs;
        if (spread == null || mean == null) return null;
        return strings.scoreNoteConsistency(
          (spread / 1000).toStringAsFixed(2),
          LapTime.fromMilliseconds(mean.round()).shortLabel,
        );
      case SessionScore.control:
        final double? g = summary.topAccelG;
        if (g == null) return null;
        final String peak = g.toStringAsFixed(2);
        // The grip half is 10 × the friction circle's roundness, so "% of the
        // circle" is read straight off the server's figure, not re-derived.
        return switch (summary.controlGripScore) {
          final double grip => strings.scoreNoteControlCircle(
            peak,
            (grip * 10).round().toString(),
          ),
          null => strings.scoreNoteControl(peak),
        };
      case SessionScore.execution:
        final int? gap = summary.timeLeftOnTableMs;
        final int? theoretical = summary.theoreticalBestMs;
        if (gap == null || theoretical == null || theoretical <= 0) return null;
        return strings.scoreNoteExecution(
          (gap / 1000).toStringAsFixed(2),
          _percent(gap / theoretical),
        );
      case SessionScore.improvement:
        final double? value = summary.scoreImprovement;
        if (value != null && ScoreFacts.isNoTrend(value)) {
          return strings.scoreNoteImprovementNone;
        }
        final double? slope = facts.slopeMsPerLap;
        final double? end = facts.endChangeFraction;
        if (slope == null || end == null || !facts.trendMatches(value)) {
          return null;
        }
        final String perLap = (slope.abs() / 1000).toStringAsFixed(2);
        final String percent = _percent(end.abs());
        return slope > 0
            ? strings.scoreNoteImprovementSlower(perLap, percent)
            : strings.scoreNoteImprovementFaster(perLap, percent);
      case SessionScore.overall:
        return null;
    }
  }

  /// Milliseconds as signed seconds with a true minus sign — "+0.35",
  /// "−0.96". The sign is kept on a tie so a zero doesn't read as missing.
  static String signedSeconds(int milliseconds) {
    final String sign = milliseconds < 0 ? '−' : '+';
    return '$sign${(milliseconds.abs() / 1000).toStringAsFixed(2)}';
  }

  static String _percent(double fraction) =>
      '${(fraction * 100).toStringAsFixed(1)}%';
}
