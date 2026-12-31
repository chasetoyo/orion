import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/geo_point.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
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

/// A whole lap-less drive, one entry per point, for the replay.
///
/// Drawn from the drive's saved telemetry, thinned with each shown channel's
/// extremes kept, so the top speed and the stops survive.
@immutable
class DriveTrace {
  const DriveTrace({
    required this.positions,
    required this.elapsedS,
    required this.values,
  });

  final List<GeoPoint> positions;

  /// Seconds from the first point, ascending.
  final List<double> elapsedS;

  /// Playback channel id to one value per point. Null where the channel had
  /// no reading, which breaks its line rather than drawing a zero.
  final Map<String, List<double?>> values;
}

/// The channels a drive can be graphed by, built-ins first.
///
/// Read from the summary's `trace_channels`, which costs no request since the
/// summary is already stored. A summary from before Perseus sent the list
/// falls back to the three every trace has always served.
List<PlaybackChannel> driveChannels(List<String>? traceChannels) {
  final List<PlaybackChannel> channels = <PlaybackChannel>[
    for (final String id in traceChannels ?? _fallback)
      ?PlaybackChannel.fromTraceId(id),
  ];
  return <PlaybackChannel>[
    for (final PlaybackChannel c in channels)
      if (c.isBuiltIn) c,
    ...engineChannels(<String>[
      for (final PlaybackChannel c in channels)
        if (!c.isBuiltIn) c.id,
    ]),
  ];
}

const List<String> _fallback = <String>['speed', 'lat_g', 'long_g'];

/// What to draw: the trace ids of the lanes on screen and the map's colour
/// channel, in that order, at most four.
@immutable
class DriveTraceKey {
  const DriveTraceKey(this.sessionId, this.traceIds);

  final String sessionId;
  final List<String> traceIds;

  @override
  bool operator ==(Object other) =>
      other is DriveTraceKey &&
      other.sessionId == sessionId &&
      listEquals(other.traceIds, traceIds);

  @override
  int get hashCode => Object.hash(sessionId, Object.hashAll(traceIds));
}

/// Enough points to move smoothly across a phone-wide chart, few enough to
/// repaint on every frame.
const int _replayPoints = 2000;

final AutoDisposeFutureProviderFamily<DriveTrace, DriveTraceKey>
driveTraceProvider = FutureProvider.autoDispose
    .family<DriveTrace, DriveTraceKey>((Ref ref, DriveTraceKey key) async {
      final List<StoredSample> samples = await ref.watch(
        sessionTelemetryProvider(key.sessionId).future,
      );
      return driveTraceFrom(samples, key.traceIds);
    }, name: 'driveTrace');

/// A free drive's route, by session id, for its list row and its summary.
final AutoDisposeStreamProviderFamily<ApiSessionTrace, String>
driveRouteProvider = StreamProvider.autoDispose.family<ApiSessionTrace, String>(
  (Ref ref, String sessionId) => watchSaved(ref, sessionId, routePiece),
  name: 'driveRoute',
);

@visibleForTesting
DriveTrace driveTraceFrom(List<StoredSample> samples, List<String> traceIds) {
  // Speed is always there: it is what the replay falls back to when nothing
  // chosen was recorded on this drive.
  final Map<String, List<double?>> series = <String, List<double?>>{
    for (final String id in <String>{'speed', ...traceIds})
      if (PlaybackChannel.fromTraceId(id) case final PlaybackChannel channel)
        channel.id: _driveSeries(channel, samples),
  }..removeWhere((_, List<double?> values) => values.every(_isMissing));

  final List<int> kept = thinnedIndices(
    series.values.toList(),
    samples.length,
    _replayPoints,
  );
  final double start = samples.isEmpty ? 0 : samples.first.elapsedS;
  return DriveTrace(
    positions: <GeoPoint>[for (final int i in kept) samples[i].position],
    elapsedS: <double>[for (final int i in kept) samples[i].elapsedS - start],
    values: <String, List<double?>>{
      for (final MapEntry<String, List<double?>> entry in series.entries)
        entry.key: <double?>[for (final int i in kept) entry.value[i]],
    },
  );
}

bool _isMissing(double? value) => value == null;

List<double?> _driveSeries(
  PlaybackChannel channel,
  List<StoredSample> samples,
) {
  if (channel.isBuiltIn) {
    final List<double?> values = seriesFor(
      channel,
      samples,
      const <Map<String, double>>[],
    );
    // How hard it cornered, not which way.
    return channel.id == PlaybackChannel.lateralGId
        ? <double?>[for (final double? v in values) v?.abs()]
        : values;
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
