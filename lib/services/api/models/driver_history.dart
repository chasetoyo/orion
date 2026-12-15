import 'package:flutter/foundation.dart';

import 'json.dart';

/// `model.PersonalBestDetail` — a driver's quickest clean lap at one track
/// configuration in one vehicle, with the names already joined in so a row
/// renders without four more requests.
///
/// **Clean laps only**, deliberately: a best set on a lap that cut a corner is
/// worse than no best at all, because through the Pace ladder it becomes a
/// benchmark every future session at that configuration is scored against and
/// which the driver can never legitimately beat.
@immutable
class ApiPersonalBest {
  const ApiPersonalBest({
    required this.id,
    required this.trackConfigId,
    required this.lapId,
    required this.sessionId,
    required this.durationMs,
    required this.lapNumber,
    this.userId,
    this.vehicleId,
    this.vehicleName,
    this.trackId,
    this.trackName,
    this.configName,
    this.achievedAt,
  });

  factory ApiPersonalBest.fromJson(Map<String, Object?> json) {
    return ApiPersonalBest(
      id: json.string('id'),
      userId: json.stringOrNull('user_id'),
      trackConfigId: json.string('track_config_id'),
      vehicleId: json.stringOrNull('vehicle_id'),
      vehicleName: json.stringOrNull('vehicle_name'),
      lapId: json.string('lap_id'),
      sessionId: json.string('session_id'),
      durationMs: json.integer('duration_ms'),
      lapNumber: json.integer('lap_number'),
      trackId: json.stringOrNull('track_id'),
      trackName: json.stringOrNull('track_name'),
      configName: json.stringOrNull('config_name'),
      achievedAt: json.dateTimeOrNull('achieved_at'),
    );
  }

  final String id;
  final String? userId;
  final String trackConfigId;

  /// Absent when the lap was recorded without a vehicle. **A category of its
  /// own, not missing data** — a lap in an unknown car isn't comparable to one
  /// in a known car, and the server's uniqueness rule treats the absence as a
  /// distinct value, so a driver holds at most one such best per
  /// configuration.
  final String? vehicleId;
  final String? vehicleName;

  final String lapId;
  final String sessionId;
  final int durationMs;
  final int lapNumber;

  final String? trackId;
  final String? trackName;
  final String? configName;
  final DateTime? achievedAt;

  /// Whether this best was set without a vehicle attached. See [vehicleId].
  bool get hasNoVehicle => vehicleId == null;
}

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
