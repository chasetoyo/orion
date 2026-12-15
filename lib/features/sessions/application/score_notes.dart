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
        return g == null
            ? null
            : strings.scoreNoteControl(g.toStringAsFixed(2));
      case SessionScore.improvement:
        final double? slope = facts.slopeMsPerLap;
        final double? end = facts.endChangeFraction;
        if (slope == null || end == null) return null;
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

/// The two halves of the Control score.
///
/// Perseus scores Control as `0.6 × (10 × roundness) + 0.4 × smoothness`
/// (`scoring/control.go`) but sends only the total, plus roundness on the g-g
/// endpoint. Smoothness is therefore solved for here. The weights are copied
/// rather than fetched: if the scorer moves them, the two bars stop summing to
/// the figure above them — a visible drift, where guessing would hide it.
class ControlBreakdown {
  const ControlBreakdown._({
    required this.usingTheCar,
    required this.smoothness,
  });

  /// Null when either input is missing — there is nothing honest to split.
  static ControlBreakdown? of({
    required double? control,
    required double? roundness,
  }) {
    if (control == null || roundness == null) return null;
    final double grip = (10 * roundness).clamp(0.0, 10.0);
    final double smooth = ((control - gripWeight * grip) / smoothWeight).clamp(
      0.0,
      10.0,
    );
    return ControlBreakdown._(usingTheCar: grip, smoothness: smooth);
  }

  static const double gripWeight = 0.60;
  static const double smoothWeight = 0.40;

  /// How round the friction circle was, 0–10.
  final double usingTheCar;

  /// How gently load went on, 0–10.
  final double smoothness;
}
