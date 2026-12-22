import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_scoring.dart';

/// Turns the scoring vocabulary into the copy a screen shows.
///
/// Lives in `application/` rather than in a widget for the same reason
/// `AppFailure.describe` lives on the failure: **no widget may switch on a
/// reason to pick a sentence.** A screen asks for the label or the
/// explanation, and gets one — including for a reason this build has never
/// heard of, which is the case that matters most, because that is the one a
/// naive `switch` would render as a bare dash.
abstract final class ScoreDisplay {
  static String label(SessionScore score, AppStrings strings) =>
      switch (score) {
        SessionScore.pace => strings.scorePace,
        SessionScore.consistency => strings.scoreConsistency,
        SessionScore.control => strings.scoreControl,
        SessionScore.execution => strings.scoreExecution,
        SessionScore.improvement => strings.scoreImprovement,
        SessionScore.overall => strings.scoreOverall,
      };

  /// What [score] measures, in a paragraph — the close of its drilldown and
  /// a section of the info sheet.
  static String infoBody(SessionScore score, AppStrings strings) =>
      switch (score) {
        SessionScore.pace => strings.scoresInfoPaceBody,
        SessionScore.consistency => strings.scoresInfoConsistencyBody,
        SessionScore.control => strings.scoresInfoControlBody,
        SessionScore.execution => strings.scoresInfoExecutionBody,
        SessionScore.improvement => strings.scoresInfoImprovementBody,
        SessionScore.overall => strings.scoresInfoBody,
      };

  /// Why [score] is null, in words a driver can act on.
  ///
  /// [reasons] is asked twice on purpose. An unrecognised reason string still
  /// means *the server explained itself and this build doesn't speak that
  /// word yet* — which deserves the generic sentence, not silence. Only a
  /// score with no entry at all returns null, and a caller that gets null has
  /// a genuine gap rather than an unspoken one.
  static String? explain(
    SessionScore score,
    ScoreReasons reasons,
    AppStrings strings,
  ) {
    final ScoreReason? reason = reasons.reasonFor(score);
    if (reason == null) {
      return reasons.hasReasonFor(score) ? strings.scoreReasonUnknown : null;
    }

    return switch (reason) {
      ScoreReason.notScoredFreeDrive ||
      ScoreReason.noLaps => strings.scoreReasonNoLaps,
      // The threshold differs per score — Consistency needs 3, Improvement 4 —
      // so the sentence names the number when the score knows it rather than
      // quoting one figure at a driver whose score needed the other.
      ScoreReason.insufficientLaps => switch (score.minimumCleanLaps) {
        final int minimum => strings.scoreReasonInsufficientLaps(minimum),
        null => strings.scoreReasonInsufficientLapsGeneric,
      },
      ScoreReason.insufficientSamples => strings.scoreReasonInsufficientSamples,
      ScoreReason.noSegments => strings.scoreReasonNoSegments,
      ScoreReason.noReference => strings.scoreReasonNoReference,
      ScoreReason.noGripEnvelope => strings.scoreReasonNoGripEnvelope,
      ScoreReason.lowConfidence => strings.scoreReasonLowConfidence,
      ScoreReason.noSubscores => strings.scoreReasonNoSubscores,
    };
  }

  /// Why the overall is missing, in the two or three words a session card has
  /// room for.
  static String cardReason(ScoreReasons reasons, AppStrings strings) =>
      switch (reasons.reasonFor(SessionScore.overall)) {
        ScoreReason.lowConfidence => strings.sessionsLowConfidence,
        ScoreReason.noSubscores => strings.sessionsNotEnoughData,
        _ => strings.scoreUnavailable,
      };

  /// The sentence shown in place of a missing score, falling back to a plain
  /// "not scored" only when the server offered no reason at all.
  static String explainOrDefault(
    SessionScore score,
    ScoreReasons reasons,
    AppStrings strings,
  ) => explain(score, reasons, strings) ?? strings.scoreUnavailable;
}
