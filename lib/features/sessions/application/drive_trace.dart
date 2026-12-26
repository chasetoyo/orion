import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/units/geo_point.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/sessions_api.dart';
import 'playback_channel.dart';
import 'session_sync_controller.dart';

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
/// Built from the trace endpoint rather than raw samples: a half-hour drive is
/// tens of thousands of samples, and `SessionStore` deliberately never holds a
/// whole session's. The trace is already downsampled with each bucket's
/// extremes kept, so the top speed and the stops survive. Held in memory for
/// the screen's lifetime only.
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
    for (final PlaybackChannel c in channels)
      if (!c.isBuiltIn) c,
  ];
}

const List<String> _fallback = <String>['speed', 'lat_g', 'long_g'];

/// What to fetch: the trace ids of the lanes on screen and the map's colour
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

/// Enough points to move smoothly across a phone-wide chart; the endpoint's
/// ceiling.
const int _replayPoints = 2000;

final AutoDisposeFutureProviderFamily<DriveTrace, DriveTraceKey>
driveTraceProvider = FutureProvider.autoDispose
    .family<DriveTrace, DriveTraceKey>((Ref ref, DriveTraceKey key) async {
      final SessionsApi api = ref.watch(sessionsApiProvider);
      final List<String> ids = key.traceIds.isEmpty
          ? const <String>['speed']
          : key.traceIds;
      Result<ApiMultiTrace> result = await api.multiTrace(
        key.sessionId,
        channels: ids,
        points: _replayPoints,
      );
      // A stale selection the server refuses still gets the route drawn.
      if (result is Err<ApiMultiTrace> && !listEquals(ids, <String>['speed'])) {
        result = await api.multiTrace(
          key.sessionId,
          channels: const <String>['speed'],
          points: _replayPoints,
        );
      }
      return switch (result) {
        Ok<ApiMultiTrace>(:final ApiMultiTrace value) => driveTraceFrom(value),
        Err<ApiMultiTrace>(:final AppFailure failure) => throw failure,
      };
    }, name: 'driveTrace');

/// Enough for the summary hero, the larger of the two places it is drawn.
const int _routePoints = 300;

/// A free drive's route, by session id, for its list row and its summary.
///
/// One trace for both, so opening a summary draws the route already on the
/// list instead of fetching a second one.
///
/// Kept once fetched, since a finished drive never changes and rows are torn
/// down as they scroll off. A failure is not kept, and is asked again after
/// the next good sync, so a list opened offline fills in once back online.
///
/// shortcut: held in memory only, so a cold start offline has no routes; store
/// them in drift if that matters.
final AutoDisposeFutureProviderFamily<ApiSessionTrace, String>
driveRouteProvider = FutureProvider.autoDispose.family<ApiSessionTrace, String>(
  (Ref ref, String sessionId) async {
    final KeepAliveLink link = ref.keepAlive();
    bool failed = false;
    ref.listen(sessionSyncControllerProvider, (
      SessionSyncState? previous,
      SessionSyncState next,
    ) {
      final bool synced =
          (previous?.isSyncing ?? false) &&
          !next.isSyncing &&
          next.failure == null;
      if (failed && synced) ref.invalidateSelf();
    });
    final Result<ApiSessionTrace> result = await ref
        .watch(sessionsApiProvider)
        .trace(sessionId, points: _routePoints);
    switch (result) {
      case Ok<ApiSessionTrace>(:final ApiSessionTrace value):
        return value;
      case Err<ApiSessionTrace>(:final AppFailure failure):
        failed = true;
        link.close();
        throw failure;
    }
  },
  name: 'driveRoute',
);

@visibleForTesting
DriveTrace driveTraceFrom(ApiMultiTrace trace) {
  final List<ApiMultiTracePoint> points = trace.points;
  if (points.isEmpty) {
    return const DriveTrace(
      positions: <GeoPoint>[],
      elapsedS: <double>[],
      values: <String, List<double?>>{},
    );
  }
  final double start = points.first.elapsedS;
  return DriveTrace(
    positions: <GeoPoint>[
      for (final ApiMultiTracePoint p in points) p.position,
    ],
    elapsedS: <double>[
      for (final ApiMultiTracePoint p in points) p.elapsedS - start,
    ],
    values: <String, List<double?>>{
      for (int c = 0; c < trace.channels.length; c++)
        if (PlaybackChannel.fromTraceId(trace.channels[c].id)
            case final PlaybackChannel channel)
          channel.id: <double?>[
            for (final ApiMultiTracePoint p in points)
              c < p.values.length ? p.values[c] : null,
          ],
    },
  );
}
