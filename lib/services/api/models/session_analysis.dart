import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import 'json.dart';
import 'session_scoring.dart';

/// `model.SegmentOpportunity` — how much time a driver is leaving in one
/// segment, measured against their own best there.
///
/// [lossMs] is **median minus best**, not mean minus best. The median is what
/// the driver actually does most laps, so the gap is time they have already
/// proved they can find rather than a theoretical ideal nobody has driven.
@immutable
class ApiSegmentOpportunity {
  const ApiSegmentOpportunity({
    required this.segmentIndex,
    required this.bestMs,
    required this.medianMs,
    required this.lossMs,
    required this.lapCount,
    this.bestLapId,
    this.bestLapNumber,
    this.spreadMs,
    this.worstMs,
    this.worstLapId,
    this.worstLapNumber,
  });

  factory ApiSegmentOpportunity.fromJson(Map<String, Object?> json) {
    return ApiSegmentOpportunity(
      segmentIndex: json.integer('segment_index'),
      bestMs: json.integer('best_ms'),
      medianMs: json.integer('median_ms'),
      lossMs: json.integer('loss_ms'),
      lapCount: json.integer('lap_count'),
      bestLapId: json.stringOrNull('best_lap_id'),
      bestLapNumber: json.integerOrNull('best_lap_number'),
      spreadMs: json.integerOrNull('spread_ms'),
      worstMs: json.integerOrNull('worst_ms'),
      worstLapId: json.stringOrNull('worst_lap_id'),
      worstLapNumber: json.integerOrNull('worst_lap_number'),
    );
  }

  final int segmentIndex;
  final int bestMs;
  final int medianMs;

  /// `medianMs - bestMs`: the time available here.
  final int lossMs;

  /// How many clean laps backed this ranking. Surfaced rather than hidden —
  /// a ranking built on two laps deserves visibly less trust than one built
  /// on twelve.
  final int lapCount;

  final String? bestLapId;
  final int? bestLapNumber;

  /// How much this segment varies lap to lap — a median absolute deviation, so
  /// one bad lap does not define it.
  ///
  /// **Asks a different question from [lossMs] and sorts differently.** Loss is
  /// Pace's question: how much time is available here. Spread is Consistency's:
  /// how reliably is this repeated at all. A segment can be repeatable and
  /// slow, or quick on its day and wildly variable, and the two want different
  /// practice — so the same array is ranked twice, once per screen.
  ///
  /// Null on a session analysed before the field shipped.
  final int? spreadMs;

  /// The slowest clean-lap time through this segment, and the lap that set it.
  /// With [bestLapNumber], the two laps a worst-vs-best overlay is drawn from —
  /// the driver's own two attempts at the same corner, which is the most direct
  /// way to show what they did differently.
  final int? worstMs;
  final String? worstLapId;
  final int? worstLapNumber;

  /// The two laps to overlay, when both ends of the comparison are known and
  /// are genuinely different laps.
  ///
  /// Null rather than a pair pointing at one lap: a lap overlaid on itself
  /// draws a flat line, and the deep link would be a row that opens a screen
  /// with nothing on it.
  ({int lap, int reference})? get worstAgainstBest {
    final int? worst = worstLapNumber;
    final int? best = bestLapNumber;
    if (worst == null || best == null || worst == best) return null;
    return (lap: worst, reference: best);
  }
}

/// `model.SessionOpportunitiesResponse` — the ranked list of where the time
/// is, sorted by [ApiSegmentOpportunity.lossMs] descending.
///
/// A configuration with no segment geometry returns an empty list and no
/// source. That is *"not available at this track"*, not a failure.
@immutable
class ApiSessionOpportunities {
  const ApiSessionOpportunities({
    required this.sessionId,
    required this.cleanLapCount,
    required this.opportunities,
    this.theoreticalBestMs,
    this.bestLapMs,
    this.segmentSource,
  });

  factory ApiSessionOpportunities.fromJson(Map<String, Object?> json) {
    return ApiSessionOpportunities(
      sessionId: json.string('session_id'),
      cleanLapCount: json.integer('clean_lap_count'),
      theoreticalBestMs: json.integerOrNull('theoretical_best_ms'),
      bestLapMs: json.integerOrNull('best_lap_ms'),
      segmentSource: SegmentSource.fromApi(json.stringOrNull('segment_source')),
      opportunities: json.objectList(
        'opportunities',
        ApiSegmentOpportunity.fromJson,
      ),
    );
  }

  final String sessionId;
  final int cleanLapCount;
  final int? theoreticalBestMs;
  final int? bestLapMs;
  final SegmentSource? segmentSource;
  final List<ApiSegmentOpportunity> opportunities;

  /// Whether this track offered any segmentation at all. Empty means the
  /// configuration carries no split lines and no corners, which is the common
  /// case across the seeded catalog.
  bool get isEmpty => opportunities.isEmpty;

  /// The same segments ranked by [ApiSegmentOpportunity.spreadMs] instead —
  /// Consistency's order rather than Pace's. See that field for why the two
  /// screens rank one array two ways.
  ///
  /// Segments with no spread are dropped rather than sorted to the bottom: a
  /// session analysed before the field shipped has none at all, and a list of
  /// segments each claiming "±0.00s" would be a fabricated ranking.
  List<ApiSegmentOpportunity> get bySpread =>
      <ApiSegmentOpportunity>[
        for (final ApiSegmentOpportunity opportunity in opportunities)
          if (opportunity.spreadMs != null) opportunity,
      ]..sort(
        (ApiSegmentOpportunity a, ApiSegmentOpportunity b) =>
            b.spreadMs!.compareTo(a.spreadMs!),
      );
}

/// `model.LapSegment` — one lap's time and behaviour through one segment.
///
/// Segment times **sum to the lap's recorded duration**: the boundaries are
/// interpolated between samples rather than snapped to them, so a segment time
/// does not quantise to the device's sample interval and a stacked bar per lap
/// is honest.
@immutable
class ApiLapSegment {
  const ApiLapSegment({
    required this.id,
    required this.lapId,
    required this.sessionId,
    required this.segmentIndex,
    required this.entryOffsetMs,
    required this.durationMs,
    required this.lapNumber,
    this.entrySpeedMph,
    this.minSpeedMph,
    this.exitSpeedMph,
    this.maxLatG,
    this.maxBrakeG,
  });

  factory ApiLapSegment.fromJson(Map<String, Object?> json) {
    return ApiLapSegment(
      id: json.string('id'),
      lapId: json.string('lap_id'),
      sessionId: json.string('session_id'),
      segmentIndex: json.integer('segment_index'),
      entryOffsetMs: json.integer('entry_offset_ms'),
      durationMs: json.integer('duration_ms'),
      lapNumber: json.integer('lap_number'),
      entrySpeedMph: json.doubleOrNull('entry_speed_mph'),
      minSpeedMph: json.doubleOrNull('min_speed_mph'),
      exitSpeedMph: json.doubleOrNull('exit_speed_mph'),
      maxLatG: json.doubleOrNull('max_lat_g'),
      maxBrakeG: json.doubleOrNull('max_brake_g'),
    );
  }

  final String id;
  final String lapId;
  final String sessionId;
  final int segmentIndex;
  final int entryOffsetMs;
  final int durationMs;

  /// Joined from `laps` for read endpoints rather than stored on the row, so
  /// it is zero on a row that didn't come through a joining query.
  final int lapNumber;

  final double? entrySpeedMph;
  final double? minSpeedMph;
  final double? exitSpeedMph;
  final double? maxLatG;
  final double? maxBrakeG;
}

/// `model.SessionSegmentsResponse` — the lap × segment matrix behind the
/// ranking.
@immutable
class ApiSessionSegments {
  const ApiSessionSegments({
    required this.sessionId,
    required this.segmentCount,
    required this.segments,
    this.segmentSource,
  });

  factory ApiSessionSegments.fromJson(Map<String, Object?> json) {
    return ApiSessionSegments(
      sessionId: json.string('session_id'),
      segmentCount: json.integer('segment_count'),
      segmentSource: SegmentSource.fromApi(json.stringOrNull('segment_source')),
      segments: json.objectList('segments', ApiLapSegment.fromJson),
    );
  }

  final String sessionId;
  final int segmentCount;
  final SegmentSource? segmentSource;
  final List<ApiLapSegment> segments;

  bool get isEmpty => segments.isEmpty;

  /// The matrix, grouped by lap and each lap's segments ordered by index —
  /// the shape a stacked bar per lap actually needs.
  Map<int, List<ApiLapSegment>> get byLap {
    final Map<int, List<ApiLapSegment>> grouped = <int, List<ApiLapSegment>>{};
    for (final ApiLapSegment segment in segments) {
      grouped.putIfAbsent(segment.lapNumber, () => <ApiLapSegment>[])
        ..add(segment)
        ..sort(
          (ApiLapSegment a, ApiLapSegment b) =>
              a.segmentIndex.compareTo(b.segmentIndex),
        );
    }
    return grouped;
  }
}

/// `model.LapCorner` — what one lap did through one corner.
///
/// Minimum apex speed is the most predictive single input to lap time and the
/// most directly coachable number here; the rest exist to explain it.
@immutable
class ApiLapCorner {
  const ApiLapCorner({
    required this.id,
    required this.lapId,
    required this.sessionId,
    required this.cornerIndex,
    required this.lapNumber,
    this.apexDistanceM,
    this.minSpeedMph,
    this.entrySpeedMph,
    this.exitSpeedMph,
    this.brakePointM,
    this.maxBrakeG,
    this.maxLatG,
    this.exitAccelTimeMs,
  });

  factory ApiLapCorner.fromJson(Map<String, Object?> json) {
    return ApiLapCorner(
      id: json.string('id'),
      lapId: json.string('lap_id'),
      sessionId: json.string('session_id'),
      cornerIndex: json.integer('corner_index'),
      lapNumber: json.integer('lap_number'),
      apexDistanceM: json.doubleOrNull('apex_distance_m'),
      minSpeedMph: json.doubleOrNull('min_speed_mph'),
      entrySpeedMph: json.doubleOrNull('entry_speed_mph'),
      exitSpeedMph: json.doubleOrNull('exit_speed_mph'),
      brakePointM: json.doubleOrNull('brake_point_m'),
      maxBrakeG: json.doubleOrNull('max_brake_g'),
      maxLatG: json.doubleOrNull('max_lat_g'),
      exitAccelTimeMs: json.integerOrNull('exit_accel_time_ms'),
    );
  }

  final String id;
  final String lapId;
  final String sessionId;
  final int cornerIndex;
  final int lapNumber;

  /// Where the driver **actually** reached minimum speed, in metres along the
  /// racing line — not where the configuration says the apex is. Reaching it
  /// forty metres early is turning in too early, and the gap between the two
  /// markers is itself the coaching.
  final double? apexDistanceM;

  final double? minSpeedMph;
  final double? entrySpeedMph;
  final double? exitSpeedMph;

  /// Metres **before** the apex at which sustained braking began, so a larger
  /// number is an *earlier* brake point. Null when no braking was detected,
  /// which is the honest answer for a flat-out kink.
  final double? brakePointM;

  final double? maxBrakeG;
  final double? maxLatG;

  /// Time from the apex spent under sustained positive longitudinal
  /// acceleration. **A proxy for throttle, not throttle** — there is no OBD
  /// channel behind it — so it is labelled as inferred wherever it is shown.
  final int? exitAccelTimeMs;
}

/// `model.CornerSummary` — one corner across every clean lap: the driver's
/// best there, their typical, and the gap.
///
/// **Ranked in mph, not seconds.** That is a product decision, not an
/// oversight: *"you're 4 mph down in T3"* changes the next lap, *"you're 0.2s
/// down in T3"* is a diagnosis with nothing attached to it. Do not convert
/// [deficitMph] into a time.
@immutable
class ApiCornerSummary {
  const ApiCornerSummary({
    required this.cornerIndex,
    required this.bestMinSpeedMph,
    required this.medianMinSpeedMph,
    required this.deficitMph,
    required this.lapCount,
    this.bestLapId,
    this.bestLapNumber,
    this.medianBrakePointM,
    this.bestBrakePointM,
  });

  factory ApiCornerSummary.fromJson(Map<String, Object?> json) {
    return ApiCornerSummary(
      cornerIndex: json.integer('corner_index'),
      bestMinSpeedMph: json.doubleValue('best_min_speed_mph'),
      medianMinSpeedMph: json.doubleValue('median_min_speed_mph'),
      deficitMph: json.doubleValue('deficit_mph'),
      lapCount: json.integer('lap_count'),
      bestLapId: json.stringOrNull('best_lap_id'),
      bestLapNumber: json.integerOrNull('best_lap_number'),
      medianBrakePointM: json.doubleOrNull('median_brake_point_m'),
      bestBrakePointM: json.doubleOrNull('best_brake_point_m'),
    );
  }

  final int cornerIndex;
  final double bestMinSpeedMph;
  final double medianMinSpeedMph;

  /// `bestMinSpeedMph - medianMinSpeedMph`: the speed the driver has already
  /// proved they can carry here and usually does not.
  final double deficitMph;

  final int lapCount;
  final String? bestLapId;
  final int? bestLapNumber;

  /// Typical and best brake points, in metres before the apex. Both null when
  /// braking wasn't detected on enough laps to compare.
  ///
  /// Pairing them is what explains a low apex speed: an early brake point with
  /// a low apex is a different mistake from a late one with a low apex, and
  /// only the second is fixed by braking later.
  final double? medianBrakePointM;
  final double? bestBrakePointM;

  /// Whether the brake point moved between the typical lap and the best one.
  /// Positive means the best lap braked *later* — fewer metres before the
  /// apex.
  double? get brakePointShiftM {
    final double? median = medianBrakePointM;
    final double? best = bestBrakePointM;
    if (median == null || best == null) return null;
    return median - best;
  }
}

/// `model.SessionCornersResponse`.
@immutable
class ApiSessionCorners {
  const ApiSessionCorners({
    required this.sessionId,
    required this.cornerCount,
    required this.corners,
    required this.summaries,
  });

  factory ApiSessionCorners.fromJson(Map<String, Object?> json) {
    return ApiSessionCorners(
      sessionId: json.string('session_id'),
      cornerCount: json.integer('corner_count'),
      corners: json.objectList('corners', ApiLapCorner.fromJson),
      summaries: json.objectList('summaries', ApiCornerSummary.fromJson),
    );
  }

  final String sessionId;

  /// How many corners the configuration offered. Zero when it carries none —
  /// the common case, and not an error.
  final int cornerCount;

  final List<ApiLapCorner> corners;

  /// Ordered by [ApiCornerSummary.deficitMph] descending: the corner where the
  /// most speed is being left comes first.
  final List<ApiCornerSummary> summaries;

  bool get isEmpty => summaries.isEmpty && corners.isEmpty;

  /// Every lap's pass through one corner, in lap order.
  List<ApiLapCorner> lapsThrough(int cornerIndex) =>
      <ApiLapCorner>[
        for (final ApiLapCorner corner in corners)
          if (corner.cornerIndex == cornerIndex) corner,
      ]..sort(
        (ApiLapCorner a, ApiLapCorner b) => a.lapNumber.compareTo(b.lapNumber),
      );
}

/// Which lap a delta trace was measured against.
enum DeltaSource {
  /// The quickest clean lap of this session.
  sessionBest('session_best'),

  /// The driver's stored best at this configuration and vehicle — which may
  /// live in an entirely different session. This is the comparison a
  /// single-session file browser structurally cannot make.
  personalBest('personal_best'),

  /// A lap the client named outright.
  explicit('explicit');

  const DeltaSource(this.apiValue);

  final String apiValue;

  static DeltaSource? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final DeltaSource source in DeltaSource.values) {
      if (source.apiValue == normalized) return source;
    }
    return null;
  }
}

/// `model.DeltaReference` — the lap on the other side of the comparison.
@immutable
class ApiDeltaReference {
  const ApiDeltaReference({
    required this.lapId,
    required this.lapNumber,
    required this.sessionId,
    required this.durationMs,
    this.source,
  });

  factory ApiDeltaReference.fromJson(Map<String, Object?> json) {
    return ApiDeltaReference(
      lapId: json.string('lap_id'),
      lapNumber: json.integer('lap_number'),
      sessionId: json.string('session_id'),
      durationMs: json.integer('duration_ms'),
      source: DeltaSource.fromApi(json.stringOrNull('source')),
    );
  }

  final String lapId;
  final int lapNumber;

  /// Not necessarily the session being viewed — a personal-best reference can
  /// come from an earlier one, which is the point of offering it.
  final String sessionId;

  final int durationMs;
  final DeltaSource? source;
}

/// `model.DeltaResponse` — cumulative time gained or lost against a reference,
/// sampled on a shared **distance** grid.
///
/// Distance, not time, is the x-axis: two laps compared by elapsed time stop
/// describing the same corner the moment they diverge, so index `i` here is the
/// same place on the track in both laps. Every list below has the same length
/// and is indexed by that grid, which the parser enforces rather than assumes —
/// a short array from a partial response would otherwise index off the end of a
/// painter mid-frame.
@immutable
class ApiSessionDelta {
  const ApiSessionDelta({
    required this.sessionId,
    required this.lapId,
    required this.lapNumber,
    required this.durationMs,
    required this.distanceM,
    required this.deltaMs,
    required this.speedMph,
    required this.referenceSpeedMph,
    required this.path,
    required this.referencePath,
    required this.reference,
  });

  factory ApiSessionDelta.fromJson(Map<String, Object?> json) {
    final List<double> distance = json.doubleList('distance_m');
    final int points = distance.length;
    return ApiSessionDelta(
      sessionId: json.string('session_id'),
      lapId: json.string('lap_id'),
      lapNumber: json.integer('lap_number'),
      durationMs: json.integer('duration_ms'),
      distanceM: distance,
      deltaMs: _sized(json.doubleList('delta_ms'), points),
      speedMph: _sized(json.doubleList('speed_mph'), points),
      referenceSpeedMph: _sized(json.doubleList('reference_speed_mph'), points),
      path: json.geoPointList('path'),
      referencePath: json.geoPointList('reference_path'),
      reference: ApiDeltaReference.fromJson(
        json.objectOrNull('reference') ?? const <String, Object?>{},
      ),
    );
  }

  /// Truncates a parallel array to the grid it claims to share, so nothing
  /// downstream has to bounds-check every index. A longer array is trimmed; a
  /// shorter one shortens the grid at the point of use rather than being
  /// padded with fabricated values.
  static List<double> _sized(List<double> values, int length) =>
      values.length <= length ? values : values.sublist(0, length);

  final String sessionId;
  final String lapId;
  final int lapNumber;

  /// The lap being examined. Compare against `reference.durationMs`.
  final int durationMs;

  final List<double> distanceM;

  /// Cumulative milliseconds against the reference at each grid point.
  /// **Negative is faster than the reference.** Opens at zero.
  final List<double> deltaMs;

  final List<double> speedMph;
  final List<double> referenceSpeedMph;

  /// The examined lap's ground track at each grid point, and the reference's.
  /// Both are drawn on the map — one line without the other says nothing.
  final List<GeoPoint> path;
  final List<GeoPoint> referencePath;

  final ApiDeltaReference reference;

  /// How many grid points every parallel array can be safely indexed to.
  int get length => <int>[
    distanceM.length,
    deltaMs.length,
    speedMph.length,
    referenceSpeedMph.length,
  ].reduce((int a, int b) => a < b ? a : b);

  bool get isEmpty => length == 0;

  /// The final cumulative delta — the lap's whole gain or loss against the
  /// reference over the distance they shared. Not the same as the difference
  /// of the two durations, because the grid spans only the common range.
  double? get finalDeltaMs => isEmpty ? null : deltaMs[length - 1];
}

/// One angular slice of the friction circle.
@immutable
class ApiGgSector {
  const ApiGgSector({
    required this.angleRad,
    required this.envelopeG,
    required this.sampleCount,
  });

  factory ApiGgSector.fromJson(Map<String, Object?> json) {
    return ApiGgSector(
      angleRad: json.doubleValue('angle_rad'),
      envelopeG: json.doubleValue('envelope_g'),
      sampleCount: json.integer('sample_count'),
    );
  }

  /// The sector's centre, measured from pure acceleration (positive
  /// longitudinal) toward pure right-hand cornering.
  final double angleRad;

  /// The 95th-percentile magnitude reached in this direction. **Zero means the
  /// driver never loaded the car this way** — which, between braking and
  /// cornering, is exactly the coaching moment, not missing data.
  final double envelopeG;

  final int sampleCount;
}

/// One downsampled accelerometer reading, in G.
@immutable
class ApiGgPoint {
  const ApiGgPoint({required this.longG, required this.latG});

  factory ApiGgPoint.fromJson(Map<String, Object?> json) => ApiGgPoint(
    longG: json.doubleValue('long_g'),
    latG: json.doubleValue('lat_g'),
  );

  final double longG;
  final double latG;
}

/// `model.GGResponse` — the friction circle the Control score reads, plus a
/// downsampled scatter to draw underneath it.
@immutable
class ApiSessionGg {
  const ApiSessionGg({
    required this.sessionId,
    required this.aligned,
    required this.peakG,
    required this.roundness,
    required this.sectors,
    required this.points,
    this.rotationRad,
    this.rotationConfidence,
  });

  factory ApiSessionGg.fromJson(Map<String, Object?> json) {
    return ApiSessionGg(
      sessionId: json.string('session_id'),
      aligned: json.boolean('aligned'),
      peakG: json.doubleValue('peak_g'),
      roundness: json.doubleValue('roundness'),
      rotationRad: json.doubleOrNull('rotation_rad'),
      rotationConfidence: json.doubleOrNull('rotation_confidence'),
      sectors: json.objectList('sectors', ApiGgSector.fromJson),
      points: json.objectList('points', ApiGgPoint.fromJson),
    );
  }

  final String sessionId;

  /// Whether the accelerometer frame was rotated into the vehicle's.
  ///
  /// **False must be said out loud.** The axes are then the device's own and
  /// the plot is a rotated blob; a driver reading a phone's mounting angle as
  /// a driving flaw is worse served than one shown nothing at all.
  final bool aligned;

  /// 95th-percentile total acceleration — the scale the envelope is drawn
  /// against, rather than a fixed axis that would flatten a slow car.
  final double peakG;

  /// The same 0–1 figure the Control score reads: the endpoint and the scorer
  /// call the same function, so the picture and the number cannot disagree.
  /// An X-shaped plot *is* the low score.
  final double roundness;

  /// The applied rotation and its fit quality, both null when alignment
  /// failed.
  final double? rotationRad;
  final double? rotationConfidence;

  /// The 16-slice envelope.
  final List<ApiGgSector> sectors;

  /// The scatter beneath it, capped at 1500 points server-side.
  final List<ApiGgPoint> points;

  bool get isEmpty => sectors.isEmpty && points.isEmpty;
}

/// What a track heatmap is coloured by.
enum TraceChannel {
  speed('speed'),

  /// Absolute lateral G. **Means nothing without frame alignment** — check
  /// the g-g response's `aligned` before offering it as an explanation of
  /// anything.
  latG('lat_g');

  const TraceChannel(this.apiValue);

  final String apiValue;

  static TraceChannel? fromApi(String? value) {
    if (value == null || value.isEmpty) return null;
    final String normalized = value.trim().toLowerCase();
    for (final TraceChannel channel in TraceChannel.values) {
      if (channel.apiValue == normalized) return channel;
    }
    return null;
  }
}

/// One point of a map trace.
@immutable
class ApiTracePoint {
  const ApiTracePoint({
    required this.position,
    required this.elapsedS,
    required this.value,
    this.distanceM,
    this.lapNumber,
  });

  factory ApiTracePoint.fromJson(Map<String, Object?> json) {
    return ApiTracePoint(
      position: GeoPoint(
        latitude: json.doubleValue('lat'),
        longitude: json.doubleValue('lng'),
      ),
      elapsedS: json.doubleValue('elapsed_s'),
      value: json.doubleValue('value'),
      distanceM: json.doubleOrNull('distance_m'),
      lapNumber: json.integerOrNull('lap_number'),
    );
  }

  final GeoPoint position;
  final double elapsedS;
  final double value;

  /// Metres along the racing line. Null where the configuration has none — the
  /// trace still draws, it just cannot be aligned against another lap.
  final double? distanceM;

  final int? lapNumber;
}

/// `model.TraceResponse` — a downsampled GPS trace coloured by one channel.
///
/// [min] and [max] arrive with the payload so the colour scale needs no second
/// pass over the points.
@immutable
class ApiSessionTrace {
  const ApiSessionTrace({
    required this.sessionId,
    required this.channel,
    required this.min,
    required this.max,
    required this.points,
    this.lapNumber,
  });

  factory ApiSessionTrace.fromJson(Map<String, Object?> json) {
    return ApiSessionTrace(
      sessionId: json.string('session_id'),
      channel: TraceChannel.fromApi(json.stringOrNull('channel')),
      min: json.doubleValue('min'),
      max: json.doubleValue('max'),
      lapNumber: json.integerOrNull('lap_number'),
      points: json.objectList('points', ApiTracePoint.fromJson),
    );
  }

  final String sessionId;

  /// Null only if a future Perseus adds a channel this build predates; the
  /// values still render, they just carry no unit label we can name.
  final TraceChannel? channel;

  final double min;
  final double max;

  /// Set when the trace was filtered to one lap.
  final int? lapNumber;

  final List<ApiTracePoint> points;

  bool get isEmpty => points.isEmpty;
}
