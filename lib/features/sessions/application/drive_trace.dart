import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/units/geo_point.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/sessions_api.dart';
import 'lap_analysis.dart';
import 'playback_channel.dart';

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

  /// Channel id ([PlaybackChannel.speedId] and the G ids) to one value per
  /// point. A channel the server could not trace is absent, not empty.
  final Map<String, List<double>> values;

  /// The built-in channels this trace actually carries, in the usual order.
  List<PlaybackChannel> get channels => <PlaybackChannel>[
    for (final PlaybackChannel channel in PlaybackChannel.builtIns)
      if (values.containsKey(channel.id)) channel,
  ];
}

/// Enough points to move smoothly across a phone-wide chart; the endpoint's
/// ceiling.
const int _replayPoints = 2000;

final AutoDisposeFutureProviderFamily<DriveTrace, String> driveTraceProvider =
    FutureProvider.autoDispose.family<DriveTrace, String>((
      Ref ref,
      String sessionId,
    ) async {
      final SessionsApi api = ref.watch(sessionsApiProvider);
      Future<Result<ApiSessionTrace>> fetch(TraceChannel channel) =>
          api.trace(sessionId, channel: channel, points: _replayPoints);

      final List<Result<ApiSessionTrace>> results =
          await Future.wait(<Future<Result<ApiSessionTrace>>>[
            fetch(TraceChannel.speed),
            fetch(TraceChannel.latG),
            fetch(TraceChannel.longG),
          ]);
      final ApiSessionTrace speed = switch (results[0]) {
        Ok<ApiSessionTrace>(:final ApiSessionTrace value) => value,
        Err<ApiSessionTrace>(:final AppFailure failure) => throw failure,
      };
      return driveTraceFrom(
        speed: speed,
        latG: switch (results[1]) {
          Ok<ApiSessionTrace>(:final ApiSessionTrace value) => value,
          Err<ApiSessionTrace>() => null,
        },
        longG: switch (results[2]) {
          Ok<ApiSessionTrace>(:final ApiSessionTrace value) => value,
          Err<ApiSessionTrace>() => null,
        },
      );
    }, name: 'driveTrace');

/// Puts the G traces on the speed trace's clock.
///
/// Each channel is downsampled around its own extremes, so the three arrive
/// with different timestamps; the speed trace is the master because its
/// points carry the positions the map draws. A G channel that failed or came
/// back empty is left out rather than plotted as zero.
@visibleForTesting
DriveTrace driveTraceFrom({
  required ApiSessionTrace speed,
  ApiSessionTrace? latG,
  ApiSessionTrace? longG,
}) {
  final List<ApiTracePoint> points = speed.points;
  if (points.isEmpty) {
    return const DriveTrace(
      positions: <GeoPoint>[],
      elapsedS: <double>[],
      values: <String, List<double>>{},
    );
  }
  final double start = points.first.elapsedS;
  final List<double> elapsed = <double>[
    for (final ApiTracePoint p in points) p.elapsedS - start,
  ];

  List<double>? resampled(ApiSessionTrace? trace) {
    if (trace == null || trace.points.length < 2) return null;
    final List<double> times = <double>[
      for (final ApiTracePoint p in trace.points) p.elapsedS - start,
    ];
    return <double>[
      for (final double t in elapsed)
        () {
          final (int i, double f) = LapAnalysis.bracketFor(times, t);
          final double a = trace.points[i].value;
          return a + (trace.points[i + 1].value - a) * f;
        }(),
    ];
  }

  final List<double>? lat = resampled(latG);
  final List<double>? long = resampled(longG);
  return DriveTrace(
    positions: <GeoPoint>[for (final ApiTracePoint p in points) p.position],
    elapsedS: elapsed,
    values: <String, List<double>>{
      PlaybackChannel.speedId: <double>[
        for (final ApiTracePoint p in points) p.value,
      ],
      PlaybackChannel.lateralGId: ?lat,
      PlaybackChannel.longitudinalGId: ?long,
    },
  );
}
