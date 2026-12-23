import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/lap_time.dart';
import '../../../services/database/stored_session.dart';
import '../../sessions/application/lap_analysis.dart';
import '../../sessions/application/sessions_providers.dart';
import 'live_delta.dart';

/// The quickest lap ever recorded on one track configuration, or null if this
/// is the driver's first time out on it.
///
/// Keyed by configuration rather than by track, for the same reason
/// `sessionsForTrackProvider` matches that way: a club layout and the full
/// course are different circuits wearing one name, and a personal best from
/// one says nothing about the other.
///
/// Read from the local catalog, so it survives a paddock with no signal — a
/// number the driver wants precisely where the connection isn't.
final AutoDisposeProviderFamily<LapTime?, String> personalBestLapProvider =
    Provider.autoDispose.family<LapTime?, String>((Ref ref, String configId) {
      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];

      int? best;
      for (final StoredSession session in sessions) {
        if (session.trackConfigId != configId) continue;
        final int? lap = session.summary?.bestLapMs;
        if (lap == null) continue;
        if (best == null || lap < best) best = lap;
      }
      return best == null ? null : LapTime.fromMilliseconds(best);
    }, name: 'personalBestLap');

/// The sessions holding the best lap at their track configuration, for marking
/// them in a list.
///
/// A configuration with one timed session is left out: there is nothing it
/// beat. On a tie the earlier session keeps the mark, because matching a best
/// is not beating it.
final AutoDisposeProvider<Set<String>> personalBestSessionIdsProvider =
    Provider.autoDispose<Set<String>>((Ref ref) {
      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];

      final Map<String, List<StoredSession>> timed =
          <String, List<StoredSession>>{};
      for (final StoredSession session in sessions) {
        final String? configId = session.trackConfigId;
        if (configId == null || session.summary?.bestLapMs == null) continue;
        (timed[configId] ??= <StoredSession>[]).add(session);
      }

      return <String>{
        for (final List<StoredSession> group in timed.values)
          if (group.length > 1) group.reduce(_quicker).id,
      };
    }, name: 'personalBestSessionIds');

StoredSession _quicker(StoredSession a, StoredSession b) {
  final int byLap = a.summary!.bestLapMs!.compareTo(b.summary!.bestLapMs!);
  if (byLap != 0) return byLap < 0 ? a : b;
  final DateTime? aStart = a.startedAt;
  final DateTime? bStart = b.startedAt;
  if (aStart == null) return b;
  return bStart == null || !bStart.isBefore(aStart) ? a : b;
}

/// Which lap owns the all-time best on one track configuration.
///
/// Found by walking every session's laps rather than trusting a session
/// summary's `bestLapMs` to name its own lap number — the summary has never
/// carried one. Laps are a cheap, unpaginated, locally-cached fetch per
/// session (`sessionLapsProvider`), so this costs nothing beyond what the
/// sessions list already pays for once.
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

      LapKey? bestKey;
      int? bestMs;
      for (final StoredSession session in sessions) {
        if (session.trackConfigId != configId) continue;
        final List<StoredLap> laps = await ref.watch(
          sessionLapsProvider(session.id).future,
        );
        final StoredLap? lap = LapAnalysis.bestAndWorstLap(laps).best;
        if (lap == null) continue;
        final int ms = lap.durationMs!;
        if (bestMs == null || ms < bestMs) {
          bestMs = ms;
          bestKey = (sessionId: session.id, lapNumber: lap.lapNumber);
        }
      }
      return bestKey;
    }, name: 'personalBestLapLocation');

/// The all-time best lap, as a distance-indexed [LapTrace] the live delta can
/// be measured against — built from **only that one lap's** samples, never a
/// whole session's worth.
///
/// Rebased on `elapsedS`, not on [StoredSample.recordedAt] or
/// [StoredLap.startedAt]: both are `DateTime` columns, and drift's default
/// column type stores those as whole-second epoch integers — a wall clock
/// reconstructed from local storage is only ever accurate to the nearest
/// second, which would make a delta meant to read to a hundredth of one
/// worthless. `elapsedS` is a plain double and survives the round trip
/// exactly, so the reference is built from that instead, anchored to the
/// lap's own first stored sample — the same "first point isn't exactly zero"
/// shape [LapTrace] already has for a live lap, just measured from the first
/// fix on disk rather than from the crossing itself.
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

/// The best session ever driven on one track configuration, or null when this
/// driver has never recorded a scored session on it.
///
/// **Ranked by the fastest lap in it, not by the score.** A driver standing in
/// the paddock asking "what have I done here" means the time on the board; the
/// score rates how the drive was executed and moves for reasons — traffic, a
/// cool-down lap, a session cut short — that have nothing to do with the number
/// they are trying to beat. Score is still shown beside it, and it is *that
/// session's* score rather than the best one ever posted, so the two numbers
/// describe the same afternoon instead of two unrelated records.
///
/// A session with no lap time falls back to the highest score, which is what a
/// summary that arrived without `best_lap_ms` leaves to say. Sessions with
/// neither are not "the best session at zero" — they are sessions with nothing
/// to report, and they are skipped.
///
/// Reads the local catalog, so it survives a paddock with no signal — the same
/// reason [personalBestLapProvider] does.
final AutoDisposeProviderFamily<StoredSession?, String>
bestSessionOnConfigProvider = Provider.autoDispose
    .family<StoredSession?, String>((Ref ref, String configId) {
      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];

      StoredSession? best;
      for (final StoredSession session in sessions) {
        if (session.trackConfigId != configId) continue;
        final StoredSessionSummary? summary = session.summary;
        if (summary == null) continue;
        if (summary.bestLapMs == null && summary.scoreOverall == null) continue;
        if (best == null || _outranks(session, best)) best = session;
      }
      return best;
    }, name: 'bestSessionOnConfig');

/// Whether [candidate] is the better drive of the two.
///
/// A lap time beats no lap time outright: a session that put a number on the
/// board is the one a driver is chasing, however well the unscored one was
/// rated.
bool _outranks(StoredSession candidate, StoredSession incumbent) {
  final int? lap = candidate.summary?.bestLapMs;
  final int? bestLap = incumbent.summary?.bestLapMs;
  if (lap != null || bestLap != null) {
    if (bestLap == null) return true;
    if (lap == null) return false;
    return lap < bestLap;
  }
  return (candidate.summary?.scoreOverall ?? 0) >
      (incumbent.summary?.scoreOverall ?? 0);
}
