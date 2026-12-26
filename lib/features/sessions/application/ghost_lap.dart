import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/geo_point.dart';
import '../../../services/database/stored_session.dart';
import 'lap_analysis.dart';
import 'sessions_providers.dart';

/// Another lap, driven again beside the one being replayed.
@immutable
class GhostLap {
  const GhostLap._({
    required this.positions,
    required this.elapsedS,
    required this.shares,
    required this.durationMs,
  });

  /// Null when the lap has no line to draw.
  static GhostLap? from(List<StoredSample> samples, {int? durationMs}) {
    if (samples.length < 2) return null;
    final double startS = samples.first.elapsedS;
    final List<double> metres = <double>[0];
    for (int i = 1; i < samples.length; i++) {
      metres.add(
        metres.last +
            haversineBetween(
              samples[i - 1].position,
              samples[i].position,
            ).metres,
      );
    }
    if (metres.last <= 0) return null;
    return GhostLap._(
      positions: <GeoPoint>[for (final StoredSample s in samples) s.position],
      elapsedS: <double>[
        for (final StoredSample s in samples) s.elapsedS - startS,
      ],
      shares: <double>[for (final double m in metres) m / metres.last],
      durationMs:
          durationMs ?? ((samples.last.elapsedS - startS) * 1000).round(),
    );
  }

  final List<GeoPoint> positions;

  /// Seconds since the lap began, one per position.
  final List<double> elapsedS;

  /// How much of the lap's distance each position is at, 0 to 1.
  final List<double> shares;

  final int durationMs;

  /// Where the ghost is [seconds] into its lap. It waits at the line once done.
  GeoPoint positionAt(double seconds) {
    final (int i, double t) = LapAnalysis.bracketFor(elapsedS, seconds);
    return GeoPoint.lerp(positions[i], positions[i + 1], t);
  }

  /// How far behind the ghost a car is that reached [share] of its lap at
  /// [seconds], in milliseconds. Negative is ahead.
  ///
  /// shortcut: matches the two by share of distance, so a corner taken much
  /// wider skews it slightly; project onto the ghost's line if that shows.
  double gapMsAt({required double share, required double seconds}) {
    final (int i, double t) = LapAnalysis.bracketFor(shares, share);
    final double ghostS = elapsedS[i] + (elapsedS[i + 1] - elapsedS[i]) * t;
    return (seconds - ghostS) * 1000;
  }
}

/// A lap as a ghost, from any session. Picking one from a session that was
/// never opened downloads that session's telemetry.
final AutoDisposeFutureProviderFamily<GhostLap?, LapKey> ghostLapProvider =
    FutureProvider.autoDispose.family<GhostLap?, LapKey>((
      Ref ref,
      LapKey key,
    ) async {
      final Future<List<StoredLap>> laps = ref.watch(
        sessionLapsProvider(key.sessionId).future,
      );
      final List<StoredSample> samples = await ref.watch(
        sessionLapSamplesProvider(key).future,
      );
      return GhostLap.from(
        samples,
        durationMs: (await laps)
            .where((StoredLap l) => l.lapNumber == key.lapNumber)
            .firstOrNull
            ?.duration
            ?.milliseconds,
      );
    }, name: 'ghostLap');

/// The driver's other sessions on the same layout, newest first.
final AutoDisposeProviderFamily<List<StoredSession>, String>
ghostSessionsProvider = Provider.autoDispose
    .family<List<StoredSession>, String>((Ref ref, String sessionId) {
      final List<StoredSession> all =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];
      final String? layout = all
          .where((StoredSession s) => s.id == sessionId)
          .firstOrNull
          ?.trackConfigId;
      if (layout == null) return const <StoredSession>[];
      final DateTime never = DateTime.fromMillisecondsSinceEpoch(0);
      return <StoredSession>[
        for (final StoredSession s in all)
          if (s.id != sessionId && s.trackConfigId == layout && !s.isFreeDrive)
            s,
      ]..sort(
        (StoredSession a, StoredSession b) =>
            (b.startedAt ?? never).compareTo(a.startedAt ?? never),
      );
    }, name: 'ghostSessions');
