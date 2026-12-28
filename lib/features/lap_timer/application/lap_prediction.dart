import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/units/geo_point.dart';

/// Where the car was, and how long into the lap.
typedef LapFix = ({GeoPoint position, Duration elapsed});

/// A finished lap, from the line to the line.
@immutable
class DrivenLap {
  const DrivenLap({required this.fixes, required this.lapTime});

  /// The longest silence a lap can hold and still say where its time went.
  static const Duration maximumGap = Duration(seconds: 4);

  final List<LapFix> fixes;
  final Duration lapTime;

  /// Whether other laps can be measured against this one. A receiver that
  /// dropped out part way leaves a straight line where the track was.
  bool get isUsable {
    if (fixes.length < 2) return false;
    Duration last = Duration.zero;
    for (final LapFix fix in fixes) {
      if (fix.elapsed - last > maximumGap) return false;
      last = fix.elapsed;
    }
    return lapTime - last <= maximumGap;
  }
}

/// Predicts the time of the lap being driven.
///
/// The prediction is the time already on the clock plus how long the rest of
/// the lap usually takes from here: the average over this session's quickest
/// few laps, nudged by how the last stretch compared with them.
///
/// **Laps are matched by position, not by distance driven.** Distance drifts
/// with every wide line and every metre of GPS noise, and the drift is worst
/// near the finish, where a prediction should be at its best.
///
/// The constants were chosen by replaying 547 recorded laps from 12
/// circuits. How the driver's own laps vary is most of the error that is left:
/// scaling the rest of the lap by the pace so far made predictions worse,
/// because a mistake in one corner says little about the next.
class LapPredictor {
  LapPredictor({this.personalBest});

  /// Stands in on the first lap, until the session has a lap of its own.
  final DrivenLap? personalBest;

  /// Quickest laps averaged. One is hostage to a lucky lap, and more than
  /// three brings in laps the driver has since improved on.
  static const int referenceLaps = 3;

  /// How much slower than the quickest a lap can be and still be averaged.
  /// Leaves out traffic, spins and cool-down laps.
  static const double slowestReference = 1.10;

  /// The share of the lap that counts as the current pace.
  static const double recentShare = 0.15;

  /// How much of the current pace is expected to carry on to the finish.
  static const double recentGain = 0.2;

  /// Bounds on the current pace, so one stop doesn't rewrite the whole lap.
  static const double _paceMargin = 0.07;

  /// Before this much of the lap there is no pace to speak of.
  static const double minimumProgress = 0.05;

  /// The same against a personal best, which says little about today until the
  /// car has shown how today compares.
  static const double minimumProgressOnBest = 0.25;

  List<DrivenLap> _laps = <DrivenLap>[];
  List<_PlacedLap> _references = <_PlacedLap>[];
  bool _isPersonalBest = false;
  _ReferenceLine? _line;

  List<LapFix> _fixes = <LapFix>[];
  _LinePlacer? _placer;

  /// Begins a lap at the point where the car crossed the line.
  void startLap(GeoPoint? crossing) {
    if (_laps.isEmpty && _line == null) {
      final DrivenLap? best = personalBest;
      if (best != null && best.isUsable) {
        _isPersonalBest = true;
        _useReferences(<DrivenLap>[best]);
      }
    }
    _fixes = <LapFix>[];
    _placer = _line == null ? null : _LinePlacer(_line!);
    if (crossing != null) {
      addFix(crossing, Duration.zero);
    }
  }

  /// Extends the lap being driven. [elapsed] is measured from its start.
  void addFix(GeoPoint position, Duration elapsed) {
    if (_fixes.isNotEmpty && elapsed <= _fixes.last.elapsed) return;
    final LapFix fix = (position: position, elapsed: elapsed);
    _fixes.add(fix);
    _placer?.place(fix);
  }

  /// Closes the lap being driven, keeping it if it is one of the quickest.
  void finishLap(GeoPoint? crossing, Duration lapTime) {
    if (crossing != null) addFix(crossing, lapTime);
    final DrivenLap lap = DrivenLap(fixes: _fixes, lapTime: lapTime);
    _fixes = <LapFix>[];
    _placer = null;
    if (!lap.isUsable) return;

    final List<DrivenLap> quickest = <DrivenLap>[..._laps, lap]
      ..sort((DrivenLap a, DrivenLap b) => a.lapTime.compareTo(b.lapTime));
    final double limit =
        quickest.first.lapTime.inMicroseconds * slowestReference;
    final List<DrivenLap> kept = quickest
        .where((DrivenLap l) => l.lapTime.inMicroseconds <= limit)
        .take(referenceLaps)
        .toList();
    if (!_isPersonalBest && listEquals(kept, _laps)) return;
    _laps = kept;
    _isPersonalBest = false;
    _useReferences(kept);
  }

  /// Measures every reference along the quickest one, which is the lap least
  /// likely to have an excursion in it.
  void _useReferences(List<DrivenLap> laps) {
    final _ReferenceLine line = _ReferenceLine(laps.first.fixes);
    _line = line;
    _references = <_PlacedLap>[
      for (final DrivenLap lap in laps)
        (
          lapTime: lap.lapTime,
          placer: lap.fixes.fold(
            _LinePlacer(line),
            (_LinePlacer placer, LapFix fix) => placer..place(fix),
          ),
        ),
    ];
  }

  /// What the lap being driven will take, or null when there is nothing honest
  /// to say: no lap to go by, too early in this one, or off the line the
  /// others took.
  Duration? predict() {
    final _LinePlacer? current = _placer;
    final _ReferenceLine? line = _line;
    if (current == null || line == null || _fixes.isEmpty) return null;
    if (!current.isOnLine || line.length <= 0) return null;

    final double station = current.station;
    final double progress = station / line.length;
    if (progress <
        (_isPersonalBest ? minimumProgressOnBest : minimumProgress)) {
      return null;
    }

    final double from = _isPersonalBest
        ? 0
        : math.max(0, station - line.length * recentShare);
    double remaining = 0;
    double usual = 0;
    for (final _PlacedLap reference in _references) {
      final double here = reference.placer.timeAt(station);
      remaining += math.max(0, reference.lapTime.inMicroseconds - here);
      usual += here - reference.placer.timeAt(from);
    }
    remaining /= _references.length;
    usual /= _references.length;

    final double elapsed = _fixes.last.elapsed.inMicroseconds.toDouble();
    final double pace = usual <= 0
        ? 1
        : (current.timeAt(station) - current.timeAt(from)) / usual;
    // A record is usually set by a warmer driver on warmer tyres, so how far
    // off it the car is does carry on, unlike a gap to laps from today.
    final double scale = _isPersonalBest
        ? pace.clamp(0.9, 1.15)
        : 1 + recentGain * (pace.clamp(1 - _paceMargin, 1 + _paceMargin) - 1);

    return Duration(microseconds: (elapsed + remaining * scale).round());
  }
}

typedef _PlacedLap = ({Duration lapTime, _LinePlacer placer});

/// One lap's path in metres, that other laps are measured along.
class _ReferenceLine {
  _ReferenceLine(List<LapFix> fixes)
    : _origin = fixes.first.position,
      _metresPerDegreeLng =
          _metresPerDegreeLat *
          math.cos(fixes.first.position.latitude * math.pi / 180) {
    for (final LapFix fix in fixes) {
      final math.Point<double> point = toMetres(fix.position);
      if (points.isEmpty) {
        points.add(point);
        stations.add(0);
        continue;
      }
      final double step = point.distanceTo(points.last);
      if (step <= 0) continue;
      stations.add(stations.last + step);
      points.add(point);
    }
  }

  static const double _metresPerDegreeLat = 6371008.8 * math.pi / 180;

  final GeoPoint _origin;
  final double _metresPerDegreeLng;

  final List<math.Point<double>> points = <math.Point<double>>[];

  /// Metres from the start of the lap to each of [points].
  final List<double> stations = <double>[];

  double get length => stations.last;

  math.Point<double> toMetres(GeoPoint point) => math.Point<double>(
    (point.longitude - _origin.longitude) * _metresPerDegreeLng,
    (point.latitude - _origin.latitude) * _metresPerDegreeLat,
  );
}

/// Follows one lap along a [_ReferenceLine].
///
/// Only looks a little way either side of where the car last was, so a track
/// that doubles back beside itself can't put it on the wrong straight.
class _LinePlacer {
  _LinePlacer(this._line);

  /// Further from the line than any track is wide: a pit lane, a run-off, or a
  /// fix that can't be trusted.
  static const double _maximumOffset = 40;

  /// A silence after which the straight line between two fixes says nothing
  /// about how far round the car got.
  static const double _gapSeconds = 2;
  static const double _fastestMetresPerSecond = 80;

  final _ReferenceLine _line;

  /// Where the lap first reached each station. Stations only increase, so a
  /// stopped car adds nothing.
  final List<double> _stations = <double>[];
  final List<double> _micros = <double>[];

  math.Point<double>? _lastPoint;
  Duration _lastElapsed = Duration.zero;

  /// Whether the last fix could be placed.
  bool isOnLine = false;

  double get station => _stations.isEmpty ? 0 : _stations.last;

  void place(LapFix fix) {
    final math.Point<double> point = _line.toMetres(fix.position);
    final double step = _lastPoint == null ? 0 : point.distanceTo(_lastPoint!);
    final double seconds = (fix.elapsed - _lastElapsed).inMicroseconds / 1e6;
    final double length = _line.length;
    final double behind = math.min(20, length / 20);
    double ahead = step * 1.5 + math.min(40, length / 12);
    if (seconds > _gapSeconds) {
      ahead = math.max(ahead, seconds * _fastestMetresPerSecond);
    }

    final ({double station, double offset}) nearest = _nearest(
      point,
      from: station - behind,
      to: station + ahead,
    );
    isOnLine = nearest.offset <= _maximumOffset;
    if (!isOnLine) return;

    _lastPoint = point;
    _lastElapsed = fix.elapsed;
    if (_stations.isEmpty || nearest.station > _stations.last) {
      _stations.add(nearest.station);
      _micros.add(fix.elapsed.inMicroseconds.toDouble());
    }
  }

  ({double station, double offset}) _nearest(
    math.Point<double> point, {
    required double from,
    required double to,
  }) {
    final List<math.Point<double>> points = _line.points;
    final List<double> stations = _line.stations;
    double bestSquared = double.infinity;
    double best = 0;
    final int first = math.max(0, _lastAtOrBefore(stations, from));
    for (int i = first; i < points.length - 1; i++) {
      if (stations[i] > to) break;
      final math.Point<double> a = points[i];
      final double dx = points[i + 1].x - a.x;
      final double dy = points[i + 1].y - a.y;
      final double t =
          (((point.x - a.x) * dx + (point.y - a.y) * dy) / (dx * dx + dy * dy))
              .clamp(0.0, 1.0);
      final double ox = point.x - a.x - t * dx;
      final double oy = point.y - a.y - t * dy;
      final double squared = ox * ox + oy * oy;
      if (squared < bestSquared) {
        bestSquared = squared;
        best = stations[i] + t * (stations[i + 1] - stations[i]);
      }
    }
    return (station: best, offset: math.sqrt(bestSquared));
  }

  /// When the lap reached [station], in microseconds from its start.
  double timeAt(double station) {
    if (_stations.isEmpty) return 0;
    if (station <= _stations.first) return _micros.first;
    if (station >= _stations.last) return _micros.last;
    final int i = _lastAtOrBefore(_stations, station);
    final double share =
        (station - _stations[i]) / (_stations[i + 1] - _stations[i]);
    return _micros[i] + share * (_micros[i + 1] - _micros[i]);
  }

  /// The index of the last of [sorted] at or before [value], or -1.
  static int _lastAtOrBefore(List<double> sorted, double value) {
    int low = -1;
    int high = sorted.length;
    while (low + 1 < high) {
      final int mid = (low + high) ~/ 2;
      if (sorted[mid] <= value) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return low;
  }
}
