import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/lap_time.dart';
import '../../../services/database/stored_session.dart';
import '../../sessions/application/lap_analysis.dart';
import '../../sessions/application/sessions_providers.dart';
import 'lap_prediction.dart';
import 'live_delta.dart';

/// The session Perseus flagged as the driver's best at [configId].
///
/// Keyed by configuration rather than by track, for the same reason
/// `sessionsForTrackProvider` matches that way: a club layout and the full
/// course are different circuits wearing one name, and a personal best from
/// one says nothing about the other.
StoredSession? _flaggedBest(List<StoredSession> sessions, String configId) {
  for (final StoredSession session in sessions) {
    if (session.trackConfigId == configId && session.isPersonalBest) {
      return session;
    }
  }
  return null;
}

/// The best lap of the driver's best session on one track configuration, or
/// null when there is none to beat yet.
///
/// Read from the local catalog, so it survives a paddock with no signal — a
/// number the driver wants precisely where the connection isn't.
final AutoDisposeProviderFamily<LapTime?, String> personalBestLapProvider =
    Provider.autoDispose.family<LapTime?, String>((Ref ref, String configId) {
      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];
      return _flaggedBest(sessions, configId)?.summary?.bestLap;
    }, name: 'personalBestLap');

/// Which lap owns the all-time best on one track configuration.
///
/// The session is the one the server flagged; its laps are read because the
/// summary's `bestLapMs` has never carried a lap number.
final AutoDisposeFutureProviderFamily<LapKey?, String>
personalBestLapLocationProvider = FutureProvider.autoDispose
    .family<LapKey?, String>((Ref ref, String configId) async {
      // `.future` rather than a synchronous `.valueOrNull` read: the catalog
      // is a stream, and reading it before its first emission would see an
      // empty list and settle on no reference the driver ever finds out was
      // wrong — awaiting it here is the only way this provider's own result
      // is ever correct on a cold read, not just once something else happens
      // to have warmed the stream first.
      final List<StoredSession> sessions = await ref.watch(
        storedSessionsProvider.future,
      );

      final StoredSession? best = _flaggedBest(sessions, configId);
      if (best == null) return null;

      final List<StoredLap> laps = await ref.watch(
        sessionLapsProvider(best.id).future,
      );
      final StoredLap? lap = LapAnalysis.bestAndWorstLap(laps).best;
      return lap == null
          ? null
          : (sessionId: best.id, lapNumber: lap.lapNumber);
    }, name: 'personalBestLapLocation');

/// The all-time best lap, as a distance-indexed [LapTrace] the live delta can
/// be measured against.
///
/// Timed on `elapsedS` from the lap's own first saved sample, not from
/// [StoredLap.startedAt]: the same "first point isn't exactly zero" shape
/// [LapTrace] already has for a live lap.
final AutoDisposeFutureProviderFamily<LapTrace?, String>
personalBestReferenceProvider = FutureProvider.autoDispose
    .family<LapTrace?, String>((Ref ref, String configId) async {
      final LapKey? key = await ref.watch(
        personalBestLapLocationProvider(configId).future,
      );
      if (key == null) return null;

      final List<StoredSample> samples = await ref.watch(
        sessionLapSamplesProvider(key).future,
      );
      if (samples.isEmpty) return null;

      final List<StoredSample> ordered = List<StoredSample>.of(samples)
        ..sort(
          (StoredSample a, StoredSample b) => a.elapsedS.compareTo(b.elapsedS),
        );
      final double anchorS = ordered.first.elapsedS;

      final LapTrace trace = LapTrace();
      for (final StoredSample sample in ordered) {
        final double sinceAnchor = sample.elapsedS - anchorS;
        if (sinceAnchor.isNegative) continue;
        trace.add(
          sample.position,
          Duration(microseconds: (sinceAnchor * 1e6).round()),
        );
      }
      return trace.isUsable ? trace : null;
    }, name: 'personalBestReference');

/// The all-time best lap, from the line to the line, for [LapPredictor] to go
/// by until the session has a lap of its own.
final AutoDisposeFutureProviderFamily<DrivenLap?, String>
personalBestDrivenLapProvider = FutureProvider.autoDispose
    .family<DrivenLap?, String>((Ref ref, String configId) async {
      final LapKey? key = await ref.watch(
        personalBestLapLocationProvider(configId).future,
      );
      if (key == null) return null;

      final List<StoredLap> laps = await ref.watch(
        sessionLapsProvider(key.sessionId).future,
      );
      final int? lapMs = laps
          .where((StoredLap lap) => lap.lapNumber == key.lapNumber)
          .firstOrNull
          ?.durationMs;
      final List<StoredSample> samples = await ref.watch(
        sessionLapSamplesProvider(key).future,
      );
      if (lapMs == null || samples.isEmpty) return null;

      final List<StoredSample> ordered = List<StoredSample>.of(samples)
        ..sort(
          (StoredSample a, StoredSample b) => a.elapsedS.compareTo(b.elapsedS),
        );
      final double firstS = ordered.first.elapsedS;
      // The samples stop short of the line at both ends, and nothing saved
      // says by how much at each, so the difference is shared between them.
      final double shortS = lapMs / 1000 - (ordered.last.elapsedS - firstS);
      final double leadS = shortS > 0 ? shortS / 2 : 0;

      final DrivenLap lap = DrivenLap(
        lapTime: Duration(milliseconds: lapMs),
        fixes: <LapFix>[
          for (final StoredSample sample in ordered)
            (
              position: sample.position,
              elapsed: Duration(
                microseconds: ((sample.elapsedS - firstS + leadS) * 1e6)
                    .round(),
              ),
            ),
        ],
      );
      return lap.isUsable ? lap : null;
    }, name: 'personalBestDrivenLap');

/// The driver's best session on one track configuration, or null when it has
/// nothing to show: neither a lap time nor a score, which is how a first drive
/// here looks until it has been analysed.
///
/// Reads the local catalog, so it survives a paddock with no signal — the same
/// reason [personalBestLapProvider] does.
final AutoDisposeProviderFamily<StoredSession?, String>
bestSessionOnConfigProvider = Provider.autoDispose
    .family<StoredSession?, String>((Ref ref, String configId) {
      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];
      final StoredSession? best = _flaggedBest(sessions, configId);
      final StoredSessionSummary? summary = best?.summary;
      return summary?.bestLapMs == null && summary?.scoreOverall == null
          ? null
          : best;
    }, name: 'bestSessionOnConfig');
