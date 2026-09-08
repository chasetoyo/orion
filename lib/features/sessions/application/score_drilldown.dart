import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';
import 'score_display.dart';

/// The five screens behind the summary's scores.
///
/// Four of them stand for a sub-score. [confidence] deliberately does not:
/// it is a gate rather than a score, and it is the only screen in the set that
/// tells a driver to fix their **recording** — remount the phone, get a clearer
/// sky, raise the sample rate — instead of to drive differently. Modelling it
/// as a fifth [SessionScore] would have put it on the 0–10 ruler and in the
/// weighted average, which is exactly what it is not.
enum ScoreDrilldown {
  pace(SessionScore.pace),
  consistency(SessionScore.consistency),
  control(SessionScore.control),
  improvement(SessionScore.improvement),
  confidence(null);

  const ScoreDrilldown(this.score);

  /// The sub-score this screen explains, or null for [confidence].
  final SessionScore? score;

  String title(AppStrings strings) => switch (score) {
    final SessionScore score => ScoreDisplay.label(score, strings),
    null => strings.confidenceTitle,
  };

  /// The paragraph describing what the figure measures.
  String infoBody(AppStrings strings) => switch (score) {
    final SessionScore score => ScoreDisplay.infoBody(score, strings),
    null => strings.scoresInfoConfidenceBody,
  };
}

/// Why a drilldown has no chart to draw, in the words the cause deserves.
///
/// A pair rather than one sentence because these screens have the room for a
/// heading and a line under it, where the summary's chip had room for neither
/// — and because the second half is the part that says what would make the
/// score appear, which is the whole reason the scorer reports a reason at all
/// instead of a dash.
typedef ScoreDrilldownEmpty = ({String title, String body});

/// Turns a null score into the screen that stands in for it.
///
/// **Nothing here ever invents a figure.** The one thing a drilldown must not
/// do is fill a missing score with a neutral 5.0, a track record, another
/// driver's lap or a target time, so the absence is rendered as content and the
/// screen says what would change it.
abstract final class ScoreDrilldownCopy {
  /// The empty state for [drilldown] on a summary that could not score it.
  ///
  /// [cleanLapCount] sharpens the insufficient-laps case from *"needs 3"* to
  /// *"needs 3, you had 1"*, and is allowed to be null: a summary that never
  /// counted its clean laps still deserves the threshold named.
  static ScoreDrilldownEmpty emptyState({
    required ScoreDrilldown drilldown,
    required ScoreReasons reasons,
    required AppStrings strings,
    int? cleanLapCount,
  }) {
    final SessionScore? score = drilldown.score;
    final ScoreReason? reason = score == null ? null : reasons.reasonFor(score);

    return switch (reason) {
      // A free drive is not a broken session. It is the shape of a drive that
      // was never going to be timed, and the summary already has a card for it
      // — so this points back there rather than pretending the score is
      // pending.
      ScoreReason.noLaps => (
        title: strings.drilldownEmptyFreeDriveTitle,
        body: strings.drilldownEmptyFreeDriveBody,
      ),
      ScoreReason.insufficientLaps => (
        title: strings.drilldownEmptyInsufficientLapsTitle,
        body: _insufficientLaps(drilldown, cleanLapCount, strings),
      ),
      ScoreReason.insufficientSamples => (
        title: strings.drilldownEmptySamplesTitle,
        body: strings.drilldownEmptySamplesBody,
      ),
      ScoreReason.noReference => (
        title: strings.drilldownEmptyNoReferenceTitle,
        body: strings.drilldownEmptyNoReferenceBody,
      ),
      ScoreReason.noGripEnvelope => (
        title: strings.drilldownEmptyGripTitle,
        body: strings.drilldownEmptyGripBody,
      ),
      ScoreReason.noSubscores => (
        title: strings.drilldownEmptyNoSubscoresTitle,
        body: strings.drilldownEmptyNoSubscoresBody,
      ),
      // Only ever reported against the overall, so a sub-score carrying it is
      // a Perseus this build does not understand. The generic sentence is the
      // honest answer, not silence.
      ScoreReason.lowConfidence || null => (
        title: strings.drilldownEmptyGenericTitle,
        body: strings.drilldownEmptyGenericBody,
      ),
    };
  }

  static String _insufficientLaps(
    ScoreDrilldown drilldown,
    int? cleanLapCount,
    AppStrings strings,
  ) {
    final String name = drilldown.title(strings);
    // Null for Pace and Control, which fail for other reasons and would have
    // no threshold to quote even if they reached here.
    final int minimum = drilldown.score?.minimumCleanLaps ?? 3;
    return switch (cleanLapCount) {
      final int count => strings.drilldownEmptyInsufficientLapsBody(
        name,
        minimum,
        count,
      ),
      null => strings.drilldownEmptyInsufficientLapsGeneric(name, minimum),
    };
  }
}

/// One of the three measurements behind the confidence figure.
///
/// The thresholds are the scorer's own, copied rather than derived: confidence
/// is a geometric mean of three normalised inputs, and the app has to draw the
/// same ramps to say which of the three is the culprit. Copying them means a
/// bar can disagree with the figure above it if Perseus moves a threshold —
/// which is a visible, fixable drift, where re-deriving them from
/// `score_confidence` would be a guess with no way to notice it was wrong.
enum ConfidenceInput {
  /// 2 clean laps or fewer is empty; 8 or more is full.
  cleanLaps(floor: 2, ceiling: 8),

  /// **Runs backwards**: 15 m or worse is empty, 5 m or better is full. A
  /// smaller reading is the better one, which is why no caller may compute a
  /// fill as `value / ceiling`.
  gpsAccuracy(floor: 15, ceiling: 5),

  /// 2 Hz or below is empty; 10 Hz or above is full.
  sampleRate(floor: 2, ceiling: 10);

  const ConfidenceInput({required this.floor, required this.ceiling});

  /// The reading that fills the bar not at all, and the one that fills it
  /// completely. [ceiling] is *below* [floor] for [gpsAccuracy].
  final double floor;
  final double ceiling;

  /// Where [value] sits between the two thresholds, 0–1, in whichever
  /// direction this input runs.
  double fractionOf(double value) {
    final double span = ceiling - floor;
    if (span == 0) return 0;
    return ((value - floor) / span).clamp(0.0, 1.0);
  }

  String label(AppStrings strings) => switch (this) {
    ConfidenceInput.cleanLaps => strings.confidenceCleanLaps,
    ConfidenceInput.gpsAccuracy => strings.confidenceGpsAccuracy,
    ConfidenceInput.sampleRate => strings.confidenceSampleRate,
  };

  /// What to do about this reading, or what it already is. Split at the
  /// midpoint of the ramp rather than at a third threshold nobody publishes.
  String advice(double fraction, AppStrings strings) {
    final bool healthy = fraction >= 0.5;
    return switch (this) {
      ConfidenceInput.cleanLaps =>
        healthy
            ? strings.confidenceAdvicePlenty
            : strings.confidenceAdviceMoreLaps,
      ConfidenceInput.gpsAccuracy =>
        healthy
            ? strings.confidenceAdviceGpsGood
            : strings.confidenceAdviceGpsPoor,
      ConfidenceInput.sampleRate =>
        healthy
            ? strings.confidenceAdviceRateGood
            : strings.confidenceAdviceRatePoor,
    };
  }

  /// The reading itself, in its own units, from the summary that carries it.
  ///
  /// Null when the session predates the component — the bar is then left out
  /// entirely rather than drawn empty, because an empty bar is a claim that
  /// the recording was bad.
  double? readingOn(StoredSessionSummary summary) => switch (this) {
    ConfidenceInput.cleanLaps => summary.cleanLapCount?.toDouble(),
    ConfidenceInput.gpsAccuracy => summary.gpsAccuracyP75M,
    ConfidenceInput.sampleRate => summary.sampleRateHz,
  };

  String reading(double value, AppStrings strings) => switch (this) {
    ConfidenceInput.cleanLaps => strings.confidenceLapsReading(value.round()),
    ConfidenceInput.gpsAccuracy => strings.confidenceGpsReading(
      value.toStringAsFixed(value < 10 ? 1 : 0),
    ),
    ConfidenceInput.sampleRate => strings.confidenceRateReading(
      value.toStringAsFixed(value < 10 ? 1 : 0),
    ),
  };
}

/// The floor `score_overall` is withheld below.
///
/// Copied from the scorer for the same reason the ramps above are, and used
/// only to caption the confidence figure — never to decide whether a score
/// exists. That decision has already been made server-side and arrives as a
/// null overall with `low_confidence` beside it.
const double kConfidenceFloor = 0.30;
