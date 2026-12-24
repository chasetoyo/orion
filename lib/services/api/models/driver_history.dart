import 'package:flutter/foundation.dart';

import 'json.dart';

/// `model.ProgressPoint` — one session's best clean lap at a configuration: a
/// single dot on the "am I getting faster" chart.
@immutable
class ApiProgressPoint {
  const ApiProgressPoint({
    required this.sessionId,
    required this.bestLapMs,
    required this.lapId,
    required this.cleanLapCount,
    this.sessionDate,
  });

  factory ApiProgressPoint.fromJson(Map<String, Object?> json) {
    return ApiProgressPoint(
      sessionId: json.string('session_id'),
      bestLapMs: json.integer('best_lap_ms'),
      lapId: json.string('lap_id'),
      cleanLapCount: json.integer('clean_lap_count'),
      sessionDate: json.dateTimeOrNull('session_date'),
    );
  }

  final String sessionId;
  final int bestLapMs;
  final String lapId;
  final int cleanLapCount;
  final DateTime? sessionDate;
}

/// `model.ProgressResponse` — a driver's history at one track configuration.
///
/// **Only sessions with at least one clean lap appear.** A session spent
/// entirely in traffic isn't evidence about pace, and plotting it would draw a
/// regression the driver never had.
@immutable
class ApiProgress {
  const ApiProgress({
    required this.trackConfigId,
    required this.points,
    this.vehicleId,
    this.personalBestMs,
    this.improvementMs,
  });

  factory ApiProgress.fromJson(Map<String, Object?> json) {
    return ApiProgress(
      trackConfigId: json.string('track_config_id'),
      vehicleId: json.stringOrNull('vehicle_id'),
      personalBestMs: json.integerOrNull('personal_best_ms'),
      improvementMs: json.integerOrNull('improvement_ms'),
      points: json.objectList('points', ApiProgressPoint.fromJson),
    );
  }

  final String trackConfigId;
  final String? vehicleId;

  /// The quickest of [points].
  final int? personalBestMs;

  /// How much quicker the last session is than the first — **positive means
  /// faster now.** Null with a single session, where "improvement" has no
  /// meaning; that is not the same as zero improvement and must not render as
  /// one.
  final int? improvementMs;

  final List<ApiProgressPoint> points;

  bool get isEmpty => points.isEmpty;

  /// Whether there is enough history to say anything about a trend. One
  /// session is a data point, not a direction.
  bool get hasTrend => points.length > 1 && improvementMs != null;
}
