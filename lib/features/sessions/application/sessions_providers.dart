import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/units/lap_time.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/database/session_store.dart';
import '../../../services/database/stored_session.dart';
import '../../lap_timer/application/recording_upload_controller.dart';
import '../../tracks/application/track_config_names.dart';
import 'lap_analysis.dart';
import 'session_filters.dart';
import 'session_listing.dart';

/// A session id plus a lap number — the family key for everything scoped to
/// one lap's playback.
typedef LapKey = ({String sessionId, int lapNumber});

/// The derived, playback-facing view of one lap: how each mini-sector
/// compares to the driver's own best, where those mini-sectors fall in
/// elapsed time, and the running time gap that comparison implies.
typedef LapPlaybackAnalysis = ({
  List<MiniSectorTone> tones,
  List<double> boundaryTimes,
  List<int> cumulativeDeltaMs,
});

/// Everything stored locally, re-emitting on every catalog change.
final StreamProvider<List<StoredSession>> storedSessionsProvider =
    StreamProvider<List<StoredSession>>((Ref ref) {
      return ref.watch(sessionStoreProvider).watchSessions();
    }, name: 'storedSessions');

/// The current search, date range and ordering.
class SessionFiltersController extends Notifier<SessionFilters> {
  static const String _sortKey = 'sessions.sort';

  KeyValueStore get _prefs => ref.read(keyValueStoreProvider);

  @override
  SessionFilters build() {
    // Only the sort preference persists — same reasoning as tracks: a search
    // string or a date range restored from a previous session would look
    // like the catalog itself had changed.
    final String? storedSort = ref
        .watch(keyValueStoreProvider)
        .getString(_sortKey);
    return SessionFilters(
      sort: SessionSort.values.firstWhere(
        (SessionSort sort) => sort.name == storedSort,
        orElse: () => SessionSort.date,
      ),
    );
  }

  void setQuery(String query) {
    if (query == state.query) return;
    state = state.copyWith(query: query);
  }

  Future<void> setSort(SessionSort sort) async {
    if (sort == state.sort) return;
    state = state.copyWith(sort: sort);
    await _prefs.setString(_sortKey, sort.name);
  }

  /// A preset from the sheet's chip row. Picking anything other than
  /// [SessionDateRange.custom] drops whatever custom bounds were set — they'd
  /// otherwise linger, inert, until custom was picked again.
  void setDateRange(SessionDateRange range) {
    if (range == state.range && range != SessionDateRange.custom) return;
    state = SessionFilters(
      query: state.query,
      range: range,
      from: range == SessionDateRange.custom ? state.from : null,
      to: range == SessionDateRange.custom ? state.to : null,
      sort: state.sort,
    );
  }

  /// The result of the custom-range spinner sheet. Sets [SessionFilters.range]
  /// to [SessionDateRange.custom] as part of the same update, so a caller
  /// never has to sequence two writes.
  void setCustomRange(DateTime from, DateTime to) {
    state = SessionFilters(
      query: state.query,
      range: SessionDateRange.custom,
      from: from,
      to: to,
      sort: state.sort,
    );
  }

  void clear() {
    final SessionFilters cleared = state.cleared();
    if (cleared == state) return;
    state = cleared;
    // The sort went back to the default too, so persist that.
    unawaited(_prefs.setString(_sortKey, cleared.sort.name));
  }
}

final NotifierProvider<SessionFiltersController, SessionFilters>
sessionFiltersProvider =
    NotifierProvider<SessionFiltersController, SessionFilters>(
      SessionFiltersController.new,
      name: 'sessionFilters',
    );

/// Local recordings that belong in the sessions list.
///
/// Everything finished but not yet confirmed back from the server. `recording`
/// is excluded because that drive is still happening and the driver is looking
/// at the stopwatch, not this list; `uploaded` is included because the server
/// has it but this device hasn't synced it down yet, and dropping the row
/// during that window is exactly the gap the placeholder exists to cover.
final Provider<List<PendingSessionListing>> pendingSessionsProvider =
    Provider<List<PendingSessionListing>>((Ref ref) {
      final List<RecordedSession> recordings =
          ref.watch(recordingsProvider).valueOrNull ??
          const <RecordedSession>[];
      final Map<String, TrackConfigNames> names = ref.watch(
        trackConfigNamesProvider,
      );

      return <PendingSessionListing>[
        for (final RecordedSession recording in recordings)
          if (recording.uploadState != RecordingUploadState.recording)
            PendingSessionListing(
              recording: recording,
              trackName: names[recording.trackConfigId]?.trackName,
              configName: names[recording.trackConfigId]?.configName,
            ),
      ];
    }, name: 'pendingSessions');

/// The list the screen renders: synced sessions plus anything still on its way.
///
/// The outer [AsyncValue] follows the stored sessions alone. Recordings are
/// best-effort — a list that waited for both streams would show its loading
/// state longer than it does today, and an error reading local recordings must
/// not blank out a session history that loaded perfectly well.
final Provider<AsyncValue<List<SessionListing>>> visibleSessionsProvider =
    Provider<AsyncValue<List<SessionListing>>>((Ref ref) {
      final SessionFilters filters = ref.watch(sessionFiltersProvider);
      final List<PendingSessionListing> pending = ref.watch(
        pendingSessionsProvider,
      );

      return ref
          .watch(storedSessionsProvider)
          .whenData(
            (List<StoredSession> sessions) => applySessionFilters(
              listings: <SessionListing>[
                ...pending,
                for (final StoredSession session in sessions)
                  SyncedSessionListing(session: session),
              ],
              filters: filters,
            ),
          );
    }, name: 'visibleSessions');

/// One session, with its track name, config name and summary already joined,
/// for the summary screen.
final AutoDisposeFutureProviderFamily<StoredSession?, String>
sessionByIdProvider = FutureProvider.autoDispose.family<StoredSession?, String>(
  (Ref ref, String id) async {
    // Re-resolves after a sync — or the on-demand summary fetch — writes.
    ref.watch(storedSessionsProvider);
    return ref.watch(sessionStoreProvider).sessionById(id);
  },
  name: 'sessionById',
);

/// The overall score of the driver's last scored session at the same layout
/// before [sessionId], for "0.6 since your last visit".
///
/// Null when there is no earlier scored visit — a first session has nothing
/// to be compared with, and saying "0.0 since" would invent one.
final AutoDisposeProviderFamily<double?, String> previousOverallProvider =
    Provider.autoDispose.family<double?, String>((Ref ref, String sessionId) {
      final List<StoredSession> sessions =
          ref.watch(storedSessionsProvider).valueOrNull ??
          const <StoredSession>[];
      StoredSession? current;
      for (final StoredSession s in sessions) {
        if (s.id == sessionId) current = s;
      }
      final String? config = current?.trackConfigId;
      final DateTime? started = current?.startedAt;
      if (config == null || started == null) return null;

      StoredSession? previous;
      for (final StoredSession s in sessions) {
        final DateTime? at = s.startedAt;
        if (s.trackConfigId != config || at == null || !at.isBefore(started)) {
          continue;
        }
        if (s.summary?.scoreOverall == null) continue;
        if (previous == null || at.isAfter(previous.startedAt!)) previous = s;
      }
      return previous?.summary?.scoreOverall;
    }, name: 'previousOverall');

/// Whether a summary is still being computed, and why the last attempt
/// failed.
///
/// Value equality is not decoration: this controller owns a [Timer], and a
/// tick that rebuilt the screen with an identical state would schedule a frame
/// forever — burning battery on a phone clamped to a windscreen, and hanging
/// `pumpAndSettle` in every test that touches the summary.
@immutable
class SessionSummaryFetch {
  const SessionSummaryFetch({this.isComputing = false, this.failure});

  /// The server answered `202 {"status": "computing"}` (or the session isn't
  /// closed yet). Not an error — a state, and one that resolves on its own.
  final bool isComputing;

  final AppFailure? failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionSummaryFetch &&
          other.isComputing == isComputing &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(isComputing, failure);
}

/// Fetches the full analysis for one session, and **polls while the server is
/// still computing one.**
///
/// Local first, but the bar is [StoredSessionSummary.isDetailed] rather than
/// merely having a summary at all. Every synced session carries the list's card
/// projection — a best lap, a lap count, a headline score — which is a cache
/// hit for a row and a cache miss for this screen: the sub-scores, the score
/// reasons, the pace reference and the theoretical best are only on the detail
/// route. Asking `hasSummary` here would read the projection as a hit and
/// render a scorecard with its contents quietly missing.
///
/// **A `202` is not a failure and not a dead end.** Perseus scores a session
/// in the background, so a summary requested seconds after a session closes is
/// genuinely on its way; surfacing that as an error would be wrong, and
/// leaving it as a permanent "check back shortly" would make a driver leave
/// the screen and come back for something that arrives on its own. So it is
/// retried, on a fixed interval, for as long as a driver is plausibly still
/// looking at the screen.
///
/// The polling is deliberately bounded rather than indefinite: after
/// [_maxAttempts] the screen keeps its quiet "scoring in progress" state and
/// the next sync — or the next visit — picks it up.
///
/// **Only a `202` is polled.** A `404` is the other thing this route answers,
/// and neither of its two causes resolves while the screen is open: the session
/// is still open server-side and has nothing to compute yet, or it is gone.
/// Deletion is a soft delete, so a session deleted on another device answers
/// 404 here for good — a dozen requests over the next minute cannot change
/// that, and the driver watching them go out gets nothing for it.
class SessionSummaryFetchController
    extends AutoDisposeFamilyAsyncNotifier<SessionSummaryFetch, String> {
  /// Long enough not to hammer a server that is mid-computation, short enough
  /// that the result lands while the driver is still on the screen.
  static const Duration retryInterval = Duration(seconds: 5);

  /// A minute of retries. Past that the wait is not about scoring latency any
  /// more, and the state the screen already shows is the honest answer.
  static const int _maxAttempts = 12;

  Timer? _timer;
  int _attempts = 0;

  @override
  Future<SessionSummaryFetch> build(String arg) async {
    ref.onDispose(() => _timer?.cancel());
    // A sync that finds the session re-scored on the server demotes the
    // cached analysis. If a screen is showing it at that moment, fetch the
    // new one now rather than the next time it is opened.
    ref.listen<bool?>(
      sessionByIdProvider(arg).select(
        (AsyncValue<StoredSession?> s) => s.valueOrNull?.summary?.isDetailed,
      ),
      (bool? before, bool? after) {
        if (before == true && after == false) ref.invalidateSelf();
      },
    );
    return _fetch();
  }

  Future<SessionSummaryFetch> _fetch() async {
    final StoredSession? cached = await ref
        .read(sessionStoreProvider)
        .sessionById(arg);
    if (cached?.summary?.isDetailed ?? false) {
      return const SessionSummaryFetch();
    }

    _attempts++;
    final Result<ApiSessionSummary?> result = await ref
        .read(sessionsApiProvider)
        .summary(arg);

    switch (result) {
      case Ok<ApiSessionSummary?>(value: final ApiSessionSummary? summary)
          when summary != null:
        await ref.read(sessionStoreProvider).upsertSummary(arg, summary);
        return const SessionSummaryFetch();

      case Ok<ApiSessionSummary?>():
        // 202: scoring is under way. Nothing to store, and nothing to
        // apologise for — ask again shortly.
        // Unless the server has already given up: polling a session nothing is
        // working on only burns requests for a minute.
        if (!(cached?.analysisStalled ?? false)) _scheduleRetry();
        return const SessionSummaryFetch(isComputing: true);

      case Err<ApiSessionSummary?>(failure: final NotFoundFailure failure):
        // A session the server still has open has no summary yet, which is the
        // same quiet state as one mid-scoring; anything else 404ing is a
        // session this account no longer has. Neither is polled — see the class
        // comment — so the stored status is the only thing that decides which
        // of the two the driver is told about.
        return _isOpen(cached)
            ? const SessionSummaryFetch(isComputing: true)
            : SessionSummaryFetch(failure: failure);

      case Err<ApiSessionSummary?>(:final AppFailure failure):
        // A transport failure is the screen's to report, and is not retried on
        // a timer: a driver in a paddock with no signal does not need a
        // request every five seconds.
        return SessionSummaryFetch(failure: failure);
    }
  }

  /// Whether the server was still recording into this session last we heard.
  static bool _isOpen(StoredSession? session) =>
      session?.status == SessionStatus.staging ||
      session?.status == SessionStatus.active;

  void _scheduleRetry() {
    if (_attempts >= _maxAttempts) return;
    _timer?.cancel();
    _timer = Timer(retryInterval, () async {
      // Re-entering through `state` rather than through `ref.invalidateSelf`
      // keeps the attempt counter, which is what bounds the polling at all.
      final SessionSummaryFetch next = await _fetch();
      // Skipped when nothing changed — see [SessionSummaryFetch]. A tick that
      // writes an identical value schedules a frame forever.
      if (state.valueOrNull == next) return;
      state = AsyncValue<SessionSummaryFetch>.data(next);
    });
  }
}

final AutoDisposeAsyncNotifierProviderFamily<
  SessionSummaryFetchController,
  SessionSummaryFetch,
  String
>
sessionSummaryFetchProvider = AsyncNotifierProvider.autoDispose
    .family<SessionSummaryFetchController, SessionSummaryFetch, String>(
      SessionSummaryFetchController.new,
      name: 'sessionSummaryFetch',
    );

/// This session's laps, local first. Laps are deliberately not part of the
/// background sync (`SessionSyncController` fetches sessions and summaries
/// only) — fetching every session's laps on every sync would be pure waste
/// for sessions nobody ever opens, so the fetch happens here instead, the
/// first time a session's laps are actually needed.
final AutoDisposeFutureProviderFamily<List<StoredLap>, String>
sessionLapsProvider = FutureProvider.autoDispose
    .family<List<StoredLap>, String>((Ref ref, String sessionId) async {
      final SessionStore store = ref.watch(sessionStoreProvider);
      final List<StoredLap> cached = await store.lapsFor(sessionId);
      if (cached.isNotEmpty) return cached;

      final Result<List<ApiLap>> result = await ref
          .watch(sessionsApiProvider)
          .laps(sessionId);
      switch (result) {
        case Ok<List<ApiLap>>(:final List<ApiLap> value):
          if (value.isEmpty) return const <StoredLap>[];
          await store.upsertLaps(sessionId, value);
          return store.lapsFor(sessionId);
        case Err<List<ApiLap>>(:final AppFailure failure):
          throw failure;
      }
    }, name: 'sessionLaps');

/// The theoretical fastest lap, built **only** from samples already cached
/// locally — never a fetch of its own. Sample data only reaches the device
/// through lap playback (Phase 11), which fetches one lap at a time on
/// purpose; pulling every lap's samples just to populate this row on the
/// summary screen would be exactly the eager whole-session fetch the sample
/// endpoint is designed to avoid. The result is progressive: it improves —
/// or first appears, once two laps qualify — as playback visits cache more
/// laps, and needs no cache-invalidation story since [ref.watch] on the
/// dependencies already re-runs it whenever a lap gets samples.
///
/// Sector boundaries fall back to three equal-distance thirds (no split-line
/// geometry lookup here) — see `LapAnalysis.sectorTimesFor`.
final AutoDisposeFutureProviderFamily<LapTime?, String>
sessionOptimalLapProvider = FutureProvider.autoDispose.family<LapTime?, String>(
  (Ref ref, String sessionId) async {
    final SessionStore store = ref.watch(sessionStoreProvider);
    final List<StoredLap> laps = await ref.watch(
      sessionLapsProvider(sessionId).future,
    );

    final List<List<LapTime>> sectorTimesPerLap = <List<LapTime>>[];
    for (final StoredLap lap in laps) {
      if (lap.isOutLap || !lap.isClosed) continue;
      final List<StoredSample> samples = await store.samplesFor(
        sessionId,
        lap.lapNumber,
      );
      if (samples.isEmpty) continue;
      sectorTimesPerLap.add(
        LapAnalysis.sectorTimesFor(
          samples: samples,
          splitLines: const <GeoSegment>[],
        ),
      );
    }

    return LapAnalysis.optimalLap(sectorTimesPerLap);
  },
  name: 'sessionOptimalLap',
);

/// One lap's telemetry, local first — the only place a whole lap's samples
/// are ever fetched, and only for the one lap actually being played back.
final AutoDisposeFutureProviderFamily<List<StoredSample>, LapKey>
sessionLapSamplesProvider = FutureProvider.autoDispose
    .family<List<StoredSample>, LapKey>((Ref ref, LapKey key) async {
      final SessionStore store = ref.watch(sessionStoreProvider);
      final List<StoredSample> cached = await store.samplesFor(
        key.sessionId,
        key.lapNumber,
      );
      if (cached.isNotEmpty) return cached;

      final Result<List<ApiTelemetrySample>> result = await ref
          .watch(sessionsApiProvider)
          .samples(key.sessionId, lap: key.lapNumber);
      switch (result) {
        case Ok<List<ApiTelemetrySample>>(
          :final List<ApiTelemetrySample> value,
        ):
          if (value.isEmpty) return const <StoredSample>[];
          await store.upsertSamples(key.sessionId, key.lapNumber, value);
          return store.samplesFor(key.sessionId, key.lapNumber);
        case Err<List<ApiTelemetrySample>>(:final AppFailure failure):
          throw failure;
      }
    }, name: 'sessionLapSamples');

/// The racing-line colouring and the live delta gauge for one lap's
/// playback, both derived from whatever *other* laps already have samples
/// cached — never a fetch beyond the one [sessionLapSamplesProvider] already
/// makes for the lap being played. A lap opened for the first time in a
/// session with no other playback history simply reads as neutral
/// everywhere; there is nothing dishonest to show instead.
final AutoDisposeFutureProviderFamily<LapPlaybackAnalysis, LapKey>
lapPlaybackAnalysisProvider = FutureProvider.autoDispose
    .family<LapPlaybackAnalysis, LapKey>((Ref ref, LapKey key) async {
      final SessionStore store = ref.watch(sessionStoreProvider);
      final List<StoredSample> currentSamples = await ref.watch(
        sessionLapSamplesProvider(key).future,
      );
      final List<MiniSector> current = LapAnalysis.miniSectorsFor(
        currentSamples,
      );

      final List<StoredLap> laps = await ref.watch(
        sessionLapsProvider(key.sessionId).future,
      );
      final List<List<MiniSector>> others = <List<MiniSector>>[];
      for (final StoredLap lap in laps) {
        if (lap.lapNumber == key.lapNumber || lap.isOutLap || !lap.isClosed) {
          continue;
        }
        final List<StoredSample> samples = await store.samplesFor(
          key.sessionId,
          lap.lapNumber,
        );
        if (samples.isEmpty) continue;
        others.add(LapAnalysis.miniSectorsFor(samples));
      }

      return (
        tones: LapAnalysis.miniSectorTones(current: current, otherLaps: others),
        boundaryTimes: LapAnalysis.miniSectorBoundaryTimes(currentSamples),
        cumulativeDeltaMs: LapAnalysis.cumulativeDeltaMs(
          current: current,
          otherLaps: others,
        ),
      );
    }, name: 'lapPlaybackAnalysis');
