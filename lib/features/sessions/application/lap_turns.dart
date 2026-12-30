import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import 'driving_line.dart';
import 'lap_analysis.dart';
import 'lap_trace.dart';

/// One lap's pass through one turn, placed on that lap's own samples.
@immutable
class LapTurn {
  const LapTurn({
    required this.corner,
    required this.apexIndex,
    required this.apexM,
    required this.startM,
    required this.endM,
    this.brakeIndex,
  });

  final ApiLapCorner corner;

  /// The sample the car was slowest at.
  final int apexIndex;

  /// The sample braking began at. Null when there was none.
  final int? brakeIndex;

  /// Metres into the lap, by the lap's own distance.
  final double apexM;

  /// Halfway to the turns either side, which is how Perseus divides the lap.
  final double startM;
  final double endM;

  /// What the track calls it: turns count from one.
  int get number => corner.cornerIndex + 1;
}

/// Places what Perseus measured on the lap's samples.
///
/// Its distances run along the driving line, and a lap is driven a little
/// wider or tighter than that. So each turn is looked for around where it
/// should be, at the sample whose speed is the slowest speed Perseus reported.
List<LapTurn> lapTurns({
  required Iterable<ApiLapCorner> corners,
  required List<double> metres,
  required List<double?> speeds,
}) {
  final List<(ApiLapCorner, int)> placed = <(ApiLapCorner, int)>[];
  for (final ApiLapCorner corner in corners) {
    final double? at = corner.apexDistanceM;
    final double? slowest = corner.minSpeedMph;
    if (at == null || slowest == null) continue;
    final double reach = math.min(_nearM + at * _drift, _farthestM);
    int? best;
    double bestCost = double.infinity;
    for (int i = 0; i < metres.length; i++) {
      final double off = (metres[i] - at).abs();
      if (off > reach) continue;
      final double? speed = speeds[i];
      if (speed == null) continue;
      final double cost = (speed - slowest).abs() * _metresPerMph + off;
      if (cost < bestCost) {
        bestCost = cost;
        best = i;
      }
    }
    if (best != null) placed.add((corner, best));
  }
  placed.sort(
    ((ApiLapCorner, int) a, (ApiLapCorner, int) b) => a.$2.compareTo(b.$2),
  );

  return <LapTurn>[
    for (int k = 0; k < placed.length; k++)
      LapTurn(
        corner: placed[k].$1,
        apexIndex: placed[k].$2,
        apexM: metres[placed[k].$2],
        startM: k == 0
            ? 0
            : (metres[placed[k - 1].$2] + metres[placed[k].$2]) / 2,
        endM: k == placed.length - 1
            ? metres.last
            : (metres[placed[k].$2] + metres[placed[k + 1].$2]) / 2,
        brakeIndex: switch (placed[k].$1.brakePointM) {
          final double before => _nearest(
            metres,
            metres[placed[k].$2] - before,
          ),
          null => null,
        },
      ),
  ];
}

/// How far from its reported distance a turn is looked for: [_nearM], and
/// [_drift] more for each metre driven, up to [_farthestM].
const double _nearM = 30;
const double _drift = 0.03;
const double _farthestM = 120;

/// How many metres off is as bad a match as one mph off.
const double _metresPerMph = 25;

int _nearest(List<double> metres, double at) {
  final (int i, double t) = LapAnalysis.bracketFor(metres, at);
  return t < 0.5 ? i : i + 1;
}

/// The turn being driven [atM] metres into the lap. Null with no turns.
LapTurn? turnAt(List<LapTurn> turns, double atM) {
  if (turns.isEmpty) return null;
  for (final LapTurn turn in turns) {
    if (atM < turn.endM) return turn;
  }
  return turns.last;
}

/// What turn [number] cost [lap] against [other], in milliseconds. Negative is
/// a gain. Null when either was not seen going through it.
double? turnCostMs(
  int number, {
  required DrivingLine? line,
  required LapTrace? lap,
  required LapTrace? other,
}) {
  for (final TurnStretch t in line?.turns ?? const <TurnStretch>[]) {
    if (t.number != number) continue;
    final double? own = lap?.msBetween(t.startM, t.endM);
    final double? against = other?.msBetween(t.startM, t.endM);
    return own == null || against == null ? null : own - against;
  }
  return null;
}

/// What the car was being asked to do.
enum DrivePhase { braking, steady, accelerating }

/// Where braking and acceleration begin, in G. The same figures Perseus
/// measures brake points and corner exits with.
const double _brakingG = 0.15;
const double _acceleratingG = 0.10;

/// How many samples either side a reading is averaged with, so a bump does
/// not flicker the line.
const int _smoothing = 2;

/// One phase per sample. Null when the lap has no usable longitudinal G, as
/// some imports do not.
List<DrivePhase>? drivePhases(List<StoredSample> samples) {
  if (!samples.any((StoredSample s) => s.accelX.abs() >= _acceleratingG)) {
    return null;
  }
  return <DrivePhase>[
    for (int i = 0; i < samples.length; i++)
      switch (_averageG(samples, i)) {
        <= -_brakingG => DrivePhase.braking,
        >= _acceleratingG => DrivePhase.accelerating,
        _ => DrivePhase.steady,
      },
  ];
}

double _averageG(List<StoredSample> samples, int at) {
  final int from = math.max(0, at - _smoothing);
  final int to = math.min(samples.length - 1, at + _smoothing);
  double sum = 0;
  for (int i = from; i <= to; i++) {
    sum += samples[i].accelX;
  }
  return sum / (to - from + 1);
}

/// Where the map looks while it follows a car [atM] metres into the lap: a
/// little ahead, averaged over the road around it.
///
/// Centring on the car itself passes every wobble of the GPS on to the whole
/// map. [closed] laps carry on past the line, so the map does not stop there.
GeoPoint followPoint(
  List<GeoPoint> positions,
  List<double> metres,
  double atM, {
  required bool closed,
}) {
  final double total = metres.last;
  // A lap can finish somewhere other than where it started.
  final bool joins =
      closed &&
      total > 0 &&
      haversineBetween(positions.first, positions.last).metres < _joinM;
  double lat = 0;
  double lng = 0;
  double weights = 0;
  for (double d = -_spreadM * 2; d <= _spreadM * 2; d += _spreadM / 4) {
    double at = atM + _aheadM + d;
    if (joins) at %= total;
    final (int i, double t) = LapAnalysis.bracketFor(metres, at);
    final GeoPoint p = GeoPoint.lerp(positions[i], positions[i + 1], t);
    final double weight = math.exp(-d * d / (2 * _spreadM * _spreadM));
    lat += p.latitude * weight;
    lng += p.longitude * weight;
    weights += weight;
  }
  return GeoPoint(latitude: lat / weights, longitude: lng / weights);
}

const double _joinM = 60;
const double _aheadM = 12;
const double _spreadM = 22;
