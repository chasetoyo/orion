import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/geo_point.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import 'drive_line.dart';
import 'lap_analysis.dart';
import 'lap_motion.dart';
import 'lap_turns.dart';
import 'playback_channel.dart';
import 'saved_session_data.dart';
import 'sessions_providers.dart';

/// A time gap between two samples longer than this is a GPS dropout, so the
/// line breaks there instead of drawing a straight chord across it. The
/// server's own threshold, from the trace endpoint's description.
const double driveGapS = 5;

/// The gap that counts as a dropout on a downsampled trace.
///
/// [driveGapS] is between raw samples, but a trace keeps only a few hundred
/// points, so on a long drive its ordinary spacing is already past five
/// seconds and every segment would read as a dropout. A break also has to
/// stand out from the trace's own spacing: four times its median.
double dropoutGapS(List<double> elapsedS) {
  if (elapsedS.length < 2) return driveGapS;
  final List<double> steps = <double>[
    for (int i = 1; i < elapsedS.length; i++) elapsedS[i] - elapsedS[i - 1],
  ]..sort();
  final double median = steps[steps.length ~/ 2];
  return median * 4 > driveGapS ? median * 4 : driveGapS;
}

/// The graphs of a drive, or of a stretch of one.
@immutable
class DriveTrace {
  const DriveTrace({
    required this.elapsedS,
    required this.values,
    required this.gapS,
  });

  /// Seconds into the drive, from 0 to its end whatever stretch is held.
  final List<double> elapsedS;

  /// Playback channel id to one value per point. Null where the channel had
  /// no reading, which breaks its line rather than drawing a zero.
  final Map<String, List<double?>> values;

  /// The longest step between points that is not a dropout.
  final double gapS;
}

/// The way a drive went, for a map to draw.
///
/// Spaced by distance, so a stop is one point and a bend is not cut short to
/// make room for the time spent at a red light.
@immutable
class DriveRoute {
  const DriveRoute({
    required this.positions,
    required this.metres,
    required this.elapsedS,
    required this.samples,
    required this.gapS,
  });

  final List<GeoPoint> positions;
  final List<double> metres;

  /// When each point was, except that a stop takes no time: two points further
  /// apart than [gapS] are either side of a dropout.
  final List<double> elapsedS;

  /// Which of the drive's samples each point is.
  final List<int> samples;
  final double gapS;
}

/// A whole lap-less drive, worked out once for its replay. The counterpart of
/// a lap's `PlaybackLap`.
///
/// A drive is an hour of samples rather than a lap's minute, so a channel is
/// only read out once something shows it, and the graphs and the map are drawn
/// from a few of the samples.
class DriveReplay {
  DriveReplay._({
    required List<StoredSample> samples,
    required this.motion,
    required this.available,
    required this.phases,
  }) : _samples = samples;

  /// Null for a drive with nothing to play.
  static DriveReplay? of(List<StoredSample> samples) {
    if (samples.length < 2) return null;
    final LapMotion motion = LapMotion.ofDrive(samples);
    if (motion.elapsedS.last <= 0) return null;
    return DriveReplay._(
      samples: samples,
      motion: motion,
      available: channelsForLap(samples),
      phases: drivePhases(samples),
    );
  }

  final List<StoredSample> _samples;
  final LapMotion motion;

  /// Every channel the drive recorded, built-ins first.
  final List<PlaybackChannel> available;

  /// Where the car braked and accelerated, one per sample. Null when the drive
  /// cannot say.
  final List<DrivePhase>? phases;

  final Map<String, List<double?>> _values = <String, List<double?>>{};
  final Map<String, (double, double)> _ranges = <String, (double, double)>{};

  double get totalS => motion.elapsedS.last;

  /// The longest step between samples that is not a dropout.
  late final double gapS = dropoutGapS(motion.elapsedS);

  /// [channel] at every sample.
  List<double?> valuesOf(PlaybackChannel channel) =>
      _values.putIfAbsent(channel.id, () => _driveSeries(channel, _samples));

  /// A channel's lowest and highest readings over the drive. Null when it has
  /// none.
  (double, double)? rangeOf(PlaybackChannel channel) {
    if (_ranges[channel.id] case final (double, double) held) return held;
    double low = double.infinity;
    double high = double.negativeInfinity;
    for (final double? v in valuesOf(channel)) {
      if (v == null || !v.isFinite) continue;
      low = math.min(low, v);
      high = math.max(high, v);
    }
    return low > high ? null : _ranges[channel.id] = (low, high);
  }

  /// The drive from the driver's seat. Null for a car that never moved.
  ///
  /// It reads the same series [show] fills in.
  late final DriveLap? drive = () {
    show(<PlaybackChannel>[
      for (final PlaybackChannel c in available)
        if (c.id == PlaybackChannel.speedId ||
            c.id == PlaybackChannel.lateralGId ||
            c.id == PlaybackChannel.longitudinalGId ||
            PlaybackSignal.ofEngineChannel(c.id) == PlaybackSignal.rpm)
          c,
    ]);
    return DriveLap.from(
      motion: motion,
      values: _values,
      origin: motion.positions.first,
      phases: phases,
      loops: false,
    );
  }();

  /// Makes [channels] ready to be read off [drive].
  void show(List<PlaybackChannel> channels) => channels.forEach(valuesOf);

  /// The route, in about [_routePoints].
  late final DriveRoute route = () {
    final List<double> at = motion.elapsedS;
    final List<double> metres = motion.metres;
    final int last = at.length - 1;
    final double apart = math.max(_leastApartM, metres.last / _routePoints);
    final List<int> kept = <int>[0];
    final List<double> seconds = <double>[0];
    void keep(int i, double step) {
      kept.add(i);
      seconds.add(seconds.last + step);
    }

    for (int i = 1; i <= last; i++) {
      final double step = at[i] - at[i - 1];
      if (step > gapS) {
        // Both sides of it, so the line breaks where the signal went.
        if (kept.last != i - 1) keep(i - 1, 0);
        keep(i, step);
      } else if (i == last || metres[i] - metres[kept.last] >= apart) {
        keep(i, 0);
      }
    }
    return DriveRoute(
      positions: <GeoPoint>[for (final int i in kept) motion.positions[i]],
      metres: <double>[for (final int i in kept) metres[i]],
      elapsedS: seconds,
      samples: kept,
      gapS: gapS,
    );
  }();

  static const int _routePoints = 3000;
  static const double _leastApartM = 3;

  (Object, DriveTrace)? _whole;
  (Object, DriveTrace)? _near;

  /// [channels] over the whole drive, thinned with each one's extremes kept,
  /// so the top speed and the stops survive.
  DriveTrace whole(List<PlaybackChannel> channels) {
    final String key = _keyOf(channels);
    if (_whole case (
      final Object held,
      final DriveTrace trace,
    ) when held == key) {
      return trace;
    }
    final DriveTrace trace = _trace(channels, 0, motion.elapsedS.length);
    _whole = (key, trace);
    return trace;
  }

  /// [channels] around [atS], in as much detail as a graph [windowS] across can
  /// show. Kept until the playhead has moved on by about that much.
  DriveTrace near(
    List<PlaybackChannel> channels,
    double atS, {
    required double windowS,
  }) {
    final int block = atS ~/ windowS;
    final Object key = (_keyOf(channels), block, windowS);
    if (_near case (
      final Object held,
      final DriveTrace trace,
    ) when held == key) {
      return trace;
    }
    final List<double> at = motion.elapsedS;
    final int from = LapAnalysis.bracketFor(at, (block - 1) * windowS).$1;
    final int to = LapAnalysis.bracketFor(at, (block + 2) * windowS).$1 + 2;
    final DriveTrace trace = _trace(channels, from, math.min(to, at.length));
    _near = (key, trace);
    return trace;
  }

  static String _keyOf(List<PlaybackChannel> channels) =>
      channels.map((PlaybackChannel c) => c.id).join('\n');

  DriveTrace _trace(List<PlaybackChannel> channels, int from, int to) {
    final List<double> at = motion.elapsedS;
    final List<List<double?>> series = <List<double?>>[
      for (final PlaybackChannel c in channels) valuesOf(c).sublist(from, to),
    ];
    final List<int> kept = thinnedIndices(series, to - from, _tracePoints);
    // The ends of the drive, without a reading, keep the graphs on its clock.
    final bool opens = from > 0;
    final bool closes = to < at.length;
    final List<double> elapsedS = <double>[
      if (opens) 0,
      for (final int i in kept) at[from + i],
      if (closes) at.last,
    ];
    return DriveTrace(
      elapsedS: elapsedS,
      values: <String, List<double?>>{
        for (final (int c, PlaybackChannel channel) in channels.indexed)
          channel.id: <double?>[
            if (opens) null,
            for (final int i in kept) series[c][i],
            if (closes) null,
          ],
      },
      gapS: math.max(gapS, dropoutGapS(elapsedS)),
    );
  }

  /// Enough points to move smoothly across a phone-wide chart, few enough to
  /// repaint on every frame.
  static const int _tracePoints = 2000;
}

/// Null when the drive recorded nothing to play.
final AutoDisposeFutureProviderFamily<DriveReplay?, String>
driveReplayProvider = FutureProvider.autoDispose.family<DriveReplay?, String>(
  (Ref ref, String sessionId) async => DriveReplay.of(
    await ref.watch(sessionTelemetryProvider(sessionId).future),
  ),
  name: 'driveReplay',
);

/// A free drive's route, by session id, for its list row and its summary.
final AutoDisposeStreamProviderFamily<ApiSessionTrace, String>
driveRouteProvider = StreamProvider.autoDispose.family<ApiSessionTrace, String>(
  (Ref ref, String sessionId) => watchSaved(ref, sessionId, routePiece),
  name: 'driveRoute',
);

List<double?> _driveSeries(
  PlaybackChannel channel,
  List<StoredSample> samples,
) {
  if (channel.isBuiltIn) {
    return seriesFor(channel, samples, const <Map<String, double>>[]);
  }
  // An engine reading holds until the next one, but not past a dropout: the
  // adapter went away, and a held value would draw a flat line.
  double? held;
  double heldAt = 0;
  return <double?>[
    for (final StoredSample sample in samples)
      () {
        if (sample.obd?[channel.id] case final double fresh) {
          held = fresh;
          heldAt = sample.elapsedS;
        }
        return sample.elapsedS - heldAt <= driveGapS ? held : null;
      }(),
  ];
}

/// About [limit] of [count] indices, in order: the ends, and for each of
/// [series] the lowest and highest value in every stretch between them.
///
/// Taking every nth point instead would lose the peaks, which are what a
/// driver looks for.
List<int> thinnedIndices(List<List<double?>> series, int count, int limit) {
  if (count <= limit || series.isEmpty) {
    return <int>[for (int i = 0; i < count; i++) i];
  }
  final Set<int> kept = <int>{0, count - 1};
  final int stretches = limit ~/ series.length ~/ 2;
  for (final List<double?> values in series) {
    for (int s = 0; s < stretches; s++) {
      final int from = s * count ~/ stretches;
      final int to = (s + 1) * count ~/ stretches;
      if (from == to) continue;
      int low = from;
      int high = from;
      for (int i = from + 1; i < to; i++) {
        final double? v = values[i];
        if (v == null) continue;
        if (values[low] == null || v < values[low]!) low = i;
        if (values[high] == null || v > values[high]!) high = i;
      }
      kept
        ..add(low)
        ..add(high);
    }
  }
  return kept.toList()..sort();
}
