import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/lap_time.dart';
import '../../../services/api/shared_session_id.dart';
import '../../../services/database/stored_session.dart';
import 'drive_trace.dart';
import 'lap_analysis.dart';
import 'lap_motion.dart';
import 'playback_channel.dart';
import 'playback_lap.dart';
import 'sessions_providers.dart';

/// Another lap, driven again beside the one being replayed.
@immutable
class GhostLap {
  const GhostLap._({
    required this.motion,
    required this.shares,
    required this.durationMs,
    required this.values,
  });

  /// Null when the lap has no line to draw.
  static GhostLap? from(List<StoredSample> samples, {int? durationMs}) =>
      ofRows(LapRows.alone(samples), durationMs: durationMs);

  /// Line to line when the laps either side were recorded too, so both laps of
  /// a comparison are measured over the same road.
  static GhostLap? ofRows(LapRows rows, {int? durationMs}) {
    if (rows.to - rows.from < 1) return null;
    final LapMotion motion = LapMotion.ofRows(rows);
    final double lengthM = motion.metres.last;
    if (lengthM <= 0) return null;
    return GhostLap._(
      motion: motion,
      shares: <double>[for (final double m in motion.metres) m / lengthM],
      durationMs: durationMs ?? (motion.elapsedS.last * 1000).round(),
      values: rows.valuesOf(channelsForLap(rows.lap)),
    );
  }

  final LapMotion motion;

  List<GeoPoint> get positions => motion.positions;

  /// Seconds since the lap began, one per position.
  List<double> get elapsedS => motion.elapsedS;

  /// How much of the lap's distance each position is at, 0 to 1.
  final List<double> shares;

  /// How far the lap was driven.
  double get lengthM => motion.metres.last;

  final int durationMs;

  /// Every channel's readings by its id, one per position.
  final Map<String, List<double?>> values;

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

/// A [ghost] set against the lap being replayed, on that lap's own clock.
///
/// Each of the ghost's readings is placed at the moment the replayed lap
/// reached the same point of the track. Graphs drawn over each other then show
/// one corner at one x, which two laps drawn against their own clocks stop
/// doing at the first tenth gained.
@immutable
class LapComparison {
  const LapComparison._({
    required this.ghost,
    required this.atS,
    required this.dropoutS,
    required this.gapMs,
    required this.losing,
  });

  /// [elapsedS] and [metres] are the replayed lap's, one per sample.
  factory LapComparison.of(
    GhostLap ghost, {
    required List<double> elapsedS,
    required List<double> metres,
  }) {
    final double total = metres.last <= 0 ? 1 : metres.last;
    final List<double> shares = <double>[
      for (final double m in metres) m / total,
    ];
    double momentAt(double share) {
      final (int i, double t) = LapAnalysis.bracketFor(shares, share);
      return elapsedS[i] + (elapsedS[i + 1] - elapsedS[i]) * t;
    }

    final List<double> gapMs = <double>[
      for (int i = 0; i < shares.length; i++)
        ghost.gapMsAt(share: shares[i], seconds: elapsedS[i]),
    ];
    // Which way the gap is going, over a stretch: from one sample to the next
    // it is mostly GPS noise.
    final List<bool> losing = <bool>[];
    int from = 0;
    int to = 0;
    for (int i = 0; i < gapMs.length; i++) {
      while (elapsedS[from] < elapsedS[i] - _trendS) {
        from++;
      }
      while (to + 1 < gapMs.length && elapsedS[to] < elapsedS[i] + _trendS) {
        to++;
      }
      losing.add(gapMs[to] > gapMs[from]);
    }

    return LapComparison._(
      gapMs: gapMs,
      losing: losing,
      ghost: ghost,
      atS: <double>[for (final double share in ghost.shares) momentAt(share)],
      dropoutS: dropoutGapS(ghost.elapsedS),
    );
  }

  final GhostLap ghost;

  /// When the replayed lap was where each of the ghost's samples is.
  final List<double> atS;

  /// How far behind the ghost the replayed lap was at each of its samples.
  final List<double> gapMs;

  /// Whether time was being lost there rather than gained.
  final List<bool> losing;

  static const double _trendS = 0.6;

  /// The longest step between the ghost's samples that is not a dropout.
  final double dropoutS;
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
      final List<StoredSample> session = await ref.watch(
        sessionTelemetryProvider(key.sessionId).future,
      );
      final LapTime? time = (await laps)
          .where((StoredLap l) => l.lapNumber == key.lapNumber)
          .firstOrNull
          ?.duration;
      return GhostLap.ofRows(
        LapRows.of(session, key.lapNumber, duration: time?.duration),
        durationMs: time?.milliseconds,
      );
    }, name: 'ghostLap');

/// The driver's other sessions on the same layout, newest first.
final AutoDisposeProviderFamily<List<StoredSession>, String>
ghostSessionsProvider = Provider.autoDispose
    .family<List<StoredSession>, String>((Ref ref, String sessionId) {
      final List<StoredSession> all =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];
      final String? layout =
          all
              .where((StoredSession s) => s.id == sessionId)
              .firstOrNull
              ?.trackConfigId
          // Another driver's isn't among this one's, and can be raced against
          // them all the same.
          ??
          ref.watch(sessionByIdProvider(sessionId)).valueOrNull?.trackConfigId;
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

/// The driver's quickest lap at this layout when another session holds it.
/// Null when this session does, since that lap is already in its own list.
///
/// Beside another driver's session it is always this driver's own, however much
/// slower: that is the lap they came to compare.
final AutoDisposeFutureProviderFamily<LapKey?, String>
personalBestLapProvider = FutureProvider.autoDispose.family<LapKey?, String>((
  Ref ref,
  String sessionId,
) async {
  int bestOf(StoredSession? s) => s?.summary?.bestLapMs ?? 1 << 62;
  final StoredSession? here = await ref.watch(
    sessionByIdProvider(sessionId).future,
  );
  StoredSession? holder = SharedSessionId.matches(sessionId) ? null : here;
  for (final StoredSession s in ref.watch(ghostSessionsProvider(sessionId))) {
    if (bestOf(s) < bestOf(holder)) holder = s;
  }
  if (holder == null || holder.id == sessionId) return null;
  final StoredLap? lap = LapAnalysis.bestAndWorstLap(
    await ref.watch(sessionLapsProvider(holder.id).future),
  ).best;
  return lap == null ? null : (sessionId: holder.id, lapNumber: lap.lapNumber);
}, name: 'personalBestLap');
