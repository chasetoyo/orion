import 'dart:math' as math;

import '../../../core/units/geo_point.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_track.dart';
import '../../tracks/application/outline_trace.dart';

/// How far round the track the car is, for the outline on the lap screen.
///
/// Only a picture. Nothing about a lap's timing is read from it.
class LapProgress {
  LapProgress._(
    this.trace, {
    required this.start,
    required this.knowsDirection,
  });

  /// Null for a layout that has no shape yet, or no start line to go from.
  static LapProgress? forConfig(StoredTrackConfig config) {
    final GeoSegment? line = TrackGeometry.parseSegment(
      config.startLine ?? config.finishLine,
    );
    if (line == null) return null;

    final TrackPath? path = TrackGeometry.parsePath(config.sampleDrivingLine);
    final OutlineTrace trace;
    if (path != null) {
      trace = OutlineTrace.fromPath(path);
    } else {
      final List<GeoPoint> corners = TrackGeometry.parsePoints(config.corners);
      if (corners.length < 3) return null;
      trace = OutlineTrace(corners, closed: true);
    }
    if (!trace.isUsable) return null;
    return LapProgress._(
      trace,
      start: trace.nearest(line.midpoint).at,
      // Corners are a shape. Nothing says which way round they are driven.
      knowsDirection: path != null,
    );
  }

  /// Past this the car is in the paddock or on the road home.
  static const double _offTrackMetres = 150;

  /// Past this the last place was no guide, and the whole track is searched.
  static const double _lostMetres = 50;

  /// How much further than the car moved to look along the outline, which cuts
  /// corners the car went round.
  static const double _slackMetres = 40;

  final OutlineTrace trace;

  /// Metres along [trace] to the start line.
  final double start;
  final bool knowsDirection;

  double? _at;
  GeoPoint? _position;
  double _travelled = 0;

  /// Metres along [trace] to the car. Null until it is on the track.
  double? get at => _at;

  /// Metres of this lap behind the car. Negative on an outline that is drawn
  /// against the way the track is driven.
  double get travelled => _travelled;

  /// The car crossed the line. Fixes land a little either side of it, so what
  /// is already past counts and what is short of it doesn't.
  void startLap() {
    final double? at = _at;
    _travelled = at == null ? 0 : _bounded(_step(start, at));
  }

  void place(GeoPoint position) {
    final double? last = _at;
    final GeoPoint? from = _position;
    _position = position;
    // Only near the last place, so a straight that runs back beside another
    // can't take the car.
    ({double at, double metres}) found = trace.nearest(
      position,
      around: last,
      within: from == null
          ? double.infinity
          : haversineBetween(from, position).metres * 1.5 + _slackMetres,
    );
    if (last != null && found.metres > _lostMetres) {
      found = trace.nearest(position);
    }
    if (found.metres > _offTrackMetres) {
      _at = null;
      return;
    }
    if (last != null) {
      _travelled = _bounded(_travelled + _step(last, found.at));
    }
    _at = found.at;
  }

  double _bounded(double metres) =>
      metres.clamp(knowsDirection ? 0 : -trace.length, trace.length);

  /// The short way from one place on the outline to another.
  double _step(double from, double to) {
    if (!trace.closed) return to - from;
    final double ahead = trace.forward(from, to);
    return ahead > trace.length / 2 ? ahead - trace.length : ahead;
  }

  /// [travelled] and [at] as shares of the outline, which is how a painter
  /// measures it.
  ({double start, double? at, double travelled}) get shares => (
    start: start / trace.length,
    at: _at == null ? null : math.min(1, _at! / trace.length),
    travelled: _travelled / trace.length,
  );
}
