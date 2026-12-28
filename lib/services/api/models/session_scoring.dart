import 'package:flutter/foundation.dart';

/// The five figures a scored session reports, and the JSON key each arrives
/// under.
///
/// The key is load-bearing rather than decorative: `score_reasons` is a map
/// from exactly these strings to why the matching score is null, so a score
/// and its explanation are looked up through one enum instead of two parallel
/// lists of literals that can drift apart.
enum SessionScore {
  pace('score_pace'),
  consistency('score_consistency'),
  control('score_control'),
  execution('score_execution'),
  improvement('score_improvement'),
  overall('score_overall');

  const SessionScore(this.jsonKey);

  final String jsonKey;

  /// The four weighted sub-scores, in the order the summary renders them.
  /// Improvement is still a score but no longer feeds the overall (scoring v4),
  /// so it is shown as a trend rather than listed here.
  /// [overall] is deliberately excluded — it is the headline the others feed,
  /// not a fifth peer.
  static const List<SessionScore> subScores = <SessionScore>[
    pace,
    consistency,
    control,
    execution,
  ];

  /// The bottom of the score's genuinely reachable range.
  ///
  /// Zero for three of them, **4.6 for [control]**: its formula takes the p95
  /// magnitude within each 22.5° sector, which biases every sector upward, so
  /// the number never approaches zero however badly a car is driven. Drawing
  /// it on a shared 0–10 axis puts it on a shorter ruler than the other three
  /// and makes a mediocre Control look like a good one. Perseus documents the
  /// compression and does not intend to remove it, so the client scales for it
  /// rather than pretending it isn't there.
  double get floor => this == SessionScore.control ? 4.6 : 0.0;

  /// The top of the reachable range. See [floor] — Control tops out below 10.
  double get ceiling => this == SessionScore.control ? 9.7 : 10.0;

  /// Where [value] sits in this score's *own* range, 0–1, for a bar's fill.
  ///
  /// Never the raw `value / 10`. A Control of 7.1 is a little over halfway up
  /// its real range and would read as a comfortable 71% on a shared axis.
  double fractionOf(double value) {
    final double span = ceiling - floor;
    if (span <= 0) return 0;
    return ((value - floor) / span).clamp(0.0, 1.0);
  }
}

/// Why a score could not be computed.
///
/// Perseus never substitutes a middle value for missing data — the v1 scorer
/// did, returning a confident-looking 5.0, and the whole point of scoring v2
/// is that it stopped. Every null carries one of these, and the UI shows the
/// reason rather than a dash.
enum ScoreReason {
  /// A free drive, which is measured and never scored.
  notScoredFreeDrive('not_scored_free_drive'),

  /// No laps at all. How a free drive was reported before
  /// [notScoredFreeDrive]. **Deliberately distinct from [insufficientLaps]**,
  /// which is a circuit session that went wrong.
  noLaps('no_laps'),

  /// Too few clean laps. Consistency and Execution need 3, Improvement 4.
  insufficientLaps('insufficient_laps'),

  /// Too few usable telemetry samples.
  insufficientSamples('insufficient_samples'),

  /// No benchmark to score against — a first-ever visit to this configuration.
  noReference('no_reference'),

  /// The accelerometer data doesn't describe a usable friction circle.
  noGripEnvelope('no_grip_envelope'),

  /// Sub-scores were computed, but the recording can't carry a headline
  /// number. Only ever appears against [SessionScore.overall], and is **not**
  /// an error state: the sub-scores are still real and still shown.
  lowConfidence('low_confidence'),

  /// The layout has neither authored split lines nor corners, so there is
  /// nothing to take a best-sector sum over. Execution only.
  noSegments('no_segments'),

  /// Every sub-score was null, so the weighted overall had no inputs.
  noSubscores('no_subscores');

  const ScoreReason(this.apiValue);

  final String apiValue;

  /// Unrecognised values map to null rather than throwing — a reason added
  /// server-side must not break an older build. Callers pair this with
  /// [ScoreReasons.hasReasonFor] so "a reason we don't recognise" still reads
  /// as an explanation rather than as no explanation at all.
  static ScoreReason? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final ScoreReason reason in ScoreReason.values) {
      if (reason.apiValue == normalized) return reason;
    }
    return null;
  }
}

/// `score_reasons` — why each null score is null.
///
/// Kept as a value object rather than a bare map so the lookup goes through
/// [SessionScore] and the raw key strings never leave this file.
@immutable
class ScoreReasons {
  const ScoreReasons(this._raw);

  const ScoreReasons.empty() : _raw = const <String, String>{};

  factory ScoreReasons.fromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) return const ScoreReasons.empty();
    return ScoreReasons(<String, String>{
      for (final MapEntry<Object?, Object?> entry in raw.entries)
        if (entry.value is String) '${entry.key}': entry.value! as String,
    });
  }

  final Map<String, String> _raw;

  ScoreReason? reasonFor(SessionScore score) =>
      ScoreReason.fromApi(_raw[score.jsonKey]);

  /// Whether the server gave *any* explanation for this score, recognised or
  /// not. A screen that only checked [reasonFor] would silently fall back to a
  /// bare dash the day Perseus adds a reason this build predates.
  bool hasReasonFor(SessionScore score) => _raw.containsKey(score.jsonKey);

  bool get isEmpty => _raw.isEmpty;

  /// These reasons with the overall's brought up to date from the session
  /// list, which carries only that one. A null [reason] beside a missing
  /// [overall] is an older Perseus saying nothing, so what is known stays.
  ScoreReasons withOverall({double? overall, String? reason}) {
    if (overall == null && reason == null) return this;
    return ScoreReasons(<String, String>{
      for (final MapEntry<String, String> e in _raw.entries)
        if (e.key != SessionScore.overall.jsonKey) e.key: e.value,
      SessionScore.overall.jsonKey: ?reason,
    });
  }

  /// Whether this is a free drive, which gets its own card rather than a
  /// scorecard of empty slots.
  ///
  /// The list only sends the overall's reason, so that is read first. Pace
  /// covers summaries from before [ScoreReason.notScoredFreeDrive].
  bool get isFreeDrive =>
      reasonFor(SessionScore.overall) == ScoreReason.notScoredFreeDrive ||
      reasonFor(SessionScore.pace) == ScoreReason.noLaps;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScoreReasons && mapEquals(other._raw, _raw);

  @override
  int get hashCode => Object.hashAllUnordered(
    _raw.entries.map(
      (MapEntry<String, String> e) => Object.hash(e.key, e.value),
    ),
  );

  /// The wire form, for round-tripping through the local cache.
  Map<String, String> toJson() => Map<String, String>.unmodifiable(_raw);
}

/// Which rung of the Pace ladder produced the benchmark a session was scored
/// against.
///
/// Carried so the app can say what Pace *means* rather than showing a bare
/// number out of ten.
enum PaceReferenceSource {
  /// The driver's own best clean lap at this configuration in this same
  /// vehicle. The comparison with no assumptions in it.
  personalBestVehicle('personal_best_vehicle'),

  /// Their best at this configuration in a *different* car, adjusted for the
  /// power-to-weight difference. Perseus calls the exponent behind that
  /// adjustment its least defensible constant, so the UI caveats it rather
  /// than presenting it as measured.
  personalBestScaled('personal_best_scaled');

  const PaceReferenceSource(this.apiValue);

  final String apiValue;

  /// Whether the benchmark came from another car and should be qualified.
  bool get isEstimated => this == PaceReferenceSource.personalBestScaled;

  static PaceReferenceSource? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final PaceReferenceSource source in PaceReferenceSource.values) {
      if (source.apiValue == normalized) return source;
    }
    return null;
  }
}

/// Where a lap's segmentation came from.
enum SegmentSource {
  /// The configuration's authored `split_lines` — the track's own sectors.
  splitLines('split_lines'),

  /// Derived: boundaries at the midpoints between detected corners, so each
  /// segment holds exactly one corner.
  corners('corners');

  const SegmentSource(this.apiValue);

  final String apiValue;

  static SegmentSource? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final SegmentSource source in SegmentSource.values) {
      if (source.apiValue == normalized) return source;
    }
    return null;
  }
}

/// How representative a lap is of the driver's actual pace.
///
/// Everything comparative — Pace, Consistency, theoretical best, opportunities
/// — is computed on [clean] alone, server-side. The app's job is to make the
/// other seven legible in a lap list rather than to re-derive them.
enum LapQuality {
  /// A representative flying lap.
  clean('clean'),

  /// Lap 0, or one starting from rest.
  out('out'),

  /// Never closed by a finish-line crossing — whatever happened between the
  /// last crossing and the timer stopping.
  in_('in'),

  /// Slow in one or two segments and normal elsewhere: lost to something other
  /// than the driver.
  traffic('traffic'),

  /// A segment 3σ slow with a speed collapse inside it — a spin or an off.
  incident('incident'),

  /// Telemetry that can't be trusted.
  invalid('invalid'),

  /// Not yet judged. **Deliberately distinct from [clean]** — older sessions
  /// carry this, and rendering it as good would launder unclassified laps into
  /// clean ones.
  unclassified('unclassified');

  const LapQuality(this.apiValue);

  final String apiValue;

  /// Whether this lap is safe to compare against others. Only [clean] is.
  bool get isClean => this == LapQuality.clean;

  /// Unrecognised values — and a lap from a Perseus that predates the column —
  /// read as [unclassified] rather than null. There is no honest third state:
  /// a lap we cannot classify has not been judged, which is exactly what
  /// [unclassified] means, and defaulting to [clean] would be the one answer
  /// that lies.
  static LapQuality fromApi(String? value) {
    if (value == null || value.isEmpty) return LapQuality.unclassified;
    final String normalized = value.trim().toLowerCase();
    for (final LapQuality quality in LapQuality.values) {
      if (quality.apiValue == normalized) return quality;
    }
    return LapQuality.unclassified;
  }
}

/// Which rule made a lap [LapQuality.invalid].
enum LapInvalidReason {
  tooFewSamples('too_few_samples'),
  poorGpsAccuracy('poor_gps_accuracy'),
  lowSampleRate('low_sample_rate'),
  shortDistance('short_distance'),
  gpsLostAtLine('gps_lost_at_line');

  const LapInvalidReason(this.apiValue);

  final String apiValue;

  /// Null for a valid lap, a code this build predates, or a Perseus that sends
  /// none.
  static LapInvalidReason? fromApi(String? value) {
    for (final LapInvalidReason reason in LapInvalidReason.values) {
      if (reason.apiValue == value) return reason;
    }
    return null;
  }
}
