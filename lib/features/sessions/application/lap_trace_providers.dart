import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/api/models/session_analysis.dart';
import '../../../services/database/stored_session.dart';
import '../../../services/database/stored_track.dart';
import '../../tracks/application/track_config_names.dart';
import '../../tracks/application/tracks_providers.dart';
import 'driving_line.dart';
import 'lap_trace.dart';
import 'saved_session_data.dart';
import 'session_insights_providers.dart';
import 'session_time_lost.dart';
import 'session_turns.dart';
import 'sessions_providers.dart';

/// The driving line of the layout a session was driven on. Null when the
/// layout has none, or is not on this phone.
final AutoDisposeProviderFamily<DrivingLine?, String>
sessionDrivingLineProvider = Provider.autoDispose.family<DrivingLine?, String>((
  Ref ref,
  String sessionId,
) {
  final String? configId = ref.watch(
    sessionByIdProvider(
      sessionId,
    ).select((AsyncValue<StoredSession?> s) => s.valueOrNull?.trackConfigId),
  );
  // A synced catalogue is all new objects. Only a changed shape matters.
  final String? shape = ref.watch(
    trackConfigsByIdProvider.select((Map<String, StoredTrackConfig> all) {
      final StoredTrackConfig? c = all[configId];
      return c == null
          ? null
          : '${c.sampleDrivingLine}|${c.corners}|${c.startLine}';
    }),
  );
  if (shape == null) return null;
  return DrivingLine.of(ref.read(trackConfigsByIdProvider)[configId]!);
}, name: 'sessionDrivingLine');

/// [sessionDrivingLineProvider], once the session and the catalogue are read.
/// Before that it is null as well, and would pass for a layout without a line.
Future<DrivingLine?> _drivingLine(Ref ref, String sessionId) async {
  await ref.watch(
    sessionByIdProvider(
      sessionId,
    ).selectAsync((StoredSession? s) => s?.trackConfigId),
  );
  await ref.watch(storedTracksProvider.selectAsync((_) => true));
  return ref.watch(sessionDrivingLineProvider(sessionId));
}

/// One lap laid along the driving line. Null when it cannot be.
final AutoDisposeFutureProviderFamily<LapTrace?, LapKey> lapTraceProvider =
    FutureProvider.autoDispose.family<LapTrace?, LapKey>((
      Ref ref,
      LapKey key,
    ) async {
      holdSaved(ref, <ProviderListenable<Object?>>[
        sessionTelemetryProvider(key.sessionId),
      ]);
      final DrivingLine? line = await _drivingLine(ref, key.sessionId);
      if (line == null) return null;
      return line.trace(await ref.watch(sessionLapSamplesProvider(key).future));
    }, name: 'lapTrace');

/// Every raced lap of a session laid along the driving line, by lap number.
final AutoDisposeFutureProviderFamily<Map<int, LapTrace>, String>
sessionTracesProvider = FutureProvider.autoDispose
    .family<Map<int, LapTrace>, String>((Ref ref, String sessionId) async {
      holdSaved(ref, <ProviderListenable<Object?>>[
        sessionLapsProvider(sessionId),
        sessionTelemetryProvider(sessionId),
      ]);
      if (await _drivingLine(ref, sessionId) == null) {
        return const <int, LapTrace>{};
      }
      final List<StoredLap> laps = await ref.watch(
        sessionLapsProvider(sessionId).future,
      );
      final Map<int, LapTrace> traces = <int, LapTrace>{};
      for (final StoredLap lap in laps) {
        if (!lap.isRaced) continue;
        final LapTrace? trace = await ref.watch(
          lapTraceProvider((
            sessionId: sessionId,
            lapNumber: lap.lapNumber,
          )).future,
        );
        if (trace != null) traces[lap.lapNumber] = trace;
      }
      return traces;
    }, name: 'sessionTraces');

/// Time lost in each turn. Null when the layout has no driving line or no
/// turns, or the session has too few clean laps.
final AutoDisposeFutureProviderFamily<SessionTurns?, String>
sessionTurnsProvider = FutureProvider.autoDispose.family<SessionTurns?, String>(
  (Ref ref, String sessionId) async {
    holdSaved(ref, <ProviderListenable<Object?>>[
      sessionLapsProvider(sessionId),
      sessionCornersProvider(sessionId),
      sessionTracesProvider(sessionId),
    ]);
    final DrivingLine? line = await _drivingLine(ref, sessionId);
    if (line == null || line.turns.isEmpty) return null;
    final (
      List<StoredLap> laps,
      ApiSessionCorners corners,
      Map<int, LapTrace> traces,
    ) = await (
      ref.watch(sessionLapsProvider(sessionId).future),
      ref.watch(sessionCornersProvider(sessionId).future),
      ref.watch(sessionTracesProvider(sessionId).future),
    ).wait;
    return SessionTurns.of(
      line: line,
      traces: <int, LapTrace>{
        for (final StoredLap lap in laps)
          if (lap.isRaced && lap.quality.isClean)
            lap.lapNumber: ?traces[lap.lapNumber],
      },
      corners: corners.corners,
    );
  },
  name: 'sessionTurns',
);

/// Every lap against the best sectors. Null when the layout has no sectors.
final AutoDisposeFutureProviderFamily<SessionTimeLost?, String>
sessionTimeLostProvider = FutureProvider.autoDispose
    .family<SessionTimeLost?, String>((Ref ref, String sessionId) async {
      holdSaved(ref, <ProviderListenable<Object?>>[
        sessionLapsProvider(sessionId),
        sessionSegmentsProvider(sessionId),
        sessionTracesProvider(sessionId),
      ]);
      final DrivingLine? line = await _drivingLine(ref, sessionId);
      final (
        List<StoredLap> laps,
        ApiSessionSegments segments,
        Map<int, LapTrace> traces,
      ) = await (
        ref.watch(sessionLapsProvider(sessionId).future),
        ref.watch(sessionSegmentsProvider(sessionId).future),
        ref.watch(sessionTracesProvider(sessionId).future),
      ).wait;
      return SessionTimeLost.of(
        laps: laps,
        segments: segments,
        line: line,
        traces: traces,
      );
    }, name: 'sessionTimeLost');
