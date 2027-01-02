import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../core/units/lap_time.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/api/shared_session_id.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/database/session_store.dart';
import '../../../services/database/stored_session.dart';
import '../../lap_timer/application/recording_upload_controller.dart';
import '../../sharing/application/shared_session.dart';
import '../../tracks/application/track_config_names.dart';
import 'lap_analysis.dart';
import 'saved_session_data.dart';
import 'session_filters.dart';
import 'session_listing.dart';
import 'session_sync_controller.dart';

/// A session id plus a lap number — the family key for everything scoped to
/// one lap's playback.
typedef LapKey = ({String sessionId, int lapNumber});

/// The derived, playback-facing view of one lap: how each mini-sector
/// compares to the driver's own best.
typedef LapPlaybackAnalysis = ({List<MiniSectorTone> tones});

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

  void togglePersonalBestsOnly() {
    state = state.copyWith(personalBestsOnly: !state.personalBestsOnly);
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
      personalBestsOnly: state.personalBestsOnly,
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
      personalBestsOnly: state.personalBestsOnly,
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
///
/// Answered on the spot when the list already holds it, which it nearly always
/// does. A read of its own, however quick, leaves a page sliding in blank.
final AutoDisposeFutureProviderFamily<StoredSession?, String>
sessionByIdProvider = FutureProvider.autoDispose.family<StoredSession?, String>(
  (Ref ref, String id) {
    if (SharedSessionId.matches(id)) {
      final AsyncValue<SharedSession> shared = ref.watch(
        sharedSessionProvider(id),
      );
      return shared.hasValue && !shared.hasError
          ? shared.requireValue.session
          : ref
                .watch(sharedSessionProvider(id).future)
                .then((SharedSession it) => it.session);
    }
    // Re-resolves after a sync — or the on-demand summary fetch — writes.
    final List<StoredSession>? listed = ref
        .watch(storedSessionsProvider)
        .valueOrNull;
    for (final StoredSession session in listed ?? const <StoredSession>[]) {
      if (session.id == id) return session;
    }
    return ref.watch(sessionStoreProvider).sessionById(id);
  },
  name: 'sessionById',
);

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
    final bool shared = SharedSessionId.matches(arg);
    final SavedSessions store = shared
        ? ref.read(sharedSessionCacheProvider)
        : ref.read(sessionStoreProvider);
    // The list row's figures aren't there yet when a link was followed in.
    if (shared) await ref.read(sessionByIdProvider(arg).future);
    final StoredSession? cached = await store.sessionById(arg);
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
        await store.upsertSummary(arg, summary);
        return const SessionSummaryFetch();

      case Ok<ApiSessionSummary?>():
        // 202: scoring is under way. Nothing to store, and nothing to
        // apologise for — ask again shortly.
        // Unless the server has already given up: polling a session nothing is
        // working on only burns requests for a minute.
        if (!(cached?.analysisStalled ?? false)) _scheduleRetry();
        return const SessionSummaryFetch(isComputing: true);

      case Err<ApiSessionSummary?>(failure: final NotFoundFailure failure):
        if (shared) {
          // It was there a moment ago, so ask whether it still can be opened.
          unawaited(ref.read(sharedSessionProvider(arg).notifier).check());
        }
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

  /// Asks for another scoring run after the server gave up, and reports why it
  /// couldn't.
  ///
  /// The sync is what tells this phone the session is being scored again, and
  /// with it that the summary is worth asking for.
  Future<AppFailure?> retryScoring() async {
    final Result<void> asked = await ref
        .read(sessionsApiProvider)
        .retrySummary(arg);
    if (asked case Err<void>(:final AppFailure failure)) return failure;
    await ref.read(sessionSyncControllerProvider.notifier).syncFresh();
    _attempts = 0;
    ref.invalidateSelf();
    return null;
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

/// This session's laps. Fetched the first time a session is opened rather than
/// by the background sync, which would be waste for sessions nobody opens.
final AutoDisposeStreamProviderFamily<List<StoredLap>, String>
sessionLapsProvider = StreamProvider.autoDispose
    .family<List<StoredLap>, String>(
      (Ref ref, String sessionId) => watchSaved(ref, sessionId, lapsPiece),
      name: 'sessionLaps',
    );

/// The optimal lap, the one figure every screen shows.
///
/// It is the server's `theoretical_best_ms`: the sum of the quickest clean-lap
/// time through each track segment, scored on real segment geometry. The lap
/// screen used to derive its own from locally cached samples cut into equal
/// thirds, which counted laps the server rejects (the out-lap, the unclosed
/// in-lap, dirty laps) and mixed in partly cached laps, so it disagreed with
/// the summary by tens of seconds. One source now, so they cannot drift.
///
/// Null when the summary has none, and when it is not quicker than the best
/// lap: an optimal lap that is slower than a lap actually driven is a stale or
/// wrong figure, not a target.
final AutoDisposeProviderFamily<LapTime?, String> sessionOptimalLapProvider =
    Provider.autoDispose.family<LapTime?, String>((Ref ref, String sessionId) {
      final StoredSessionSummary? summary = ref
          .watch(sessionByIdProvider(sessionId))
          .valueOrNull
          ?.summary;
      final LapTime? optimal = summary?.theoreticalBest;
      final LapTime? best = summary?.bestLap;
      if (optimal == null) return null;
      if (best != null && optimal.milliseconds > best.milliseconds) return null;
      return optimal;
    }, name: 'sessionOptimalLap');

/// A whole session's telemetry, about ten samples a second. What every
/// playback, map and sector figure is drawn from.
final AutoDisposeStreamProviderFamily<List<StoredSample>, String>
sessionTelemetryProvider = StreamProvider.autoDispose
    .family<List<StoredSample>, String>(
      (Ref ref, String sessionId) => watchSaved(ref, sessionId, telemetryPiece),
      name: 'sessionTelemetry',
    );

/// One lap's share of it.
final AutoDisposeFutureProviderFamily<List<StoredSample>, LapKey>
sessionLapSamplesProvider = FutureProvider.autoDispose
    .family<List<StoredSample>, LapKey>((Ref ref, LapKey key) async {
      final List<StoredSample> samples = await ref.watch(
        sessionTelemetryProvider(key.sessionId).future,
      );
      return <StoredSample>[
        for (final StoredSample sample in samples)
          if (sample.lapNumber == key.lapNumber) sample,
      ];
    }, name: 'sessionLapSamples');

/// The laps a replay steps through, in order: the ones the lap list offers,
/// less any with no telemetry to play.
final AutoDisposeProviderFamily<List<int>, String> playableLapsProvider =
    Provider.autoDispose.family<List<int>, String>((Ref ref, String sessionId) {
      final Map<int, int> samples = <int, int>{};
      for (final StoredSample s
          in ref.watch(sessionTelemetryProvider(sessionId)).valueOrNull ??
              const <StoredSample>[]) {
        if (s.lapNumber case final int n) samples[n] = (samples[n] ?? 0) + 1;
      }
      return <int>[
        for (final StoredLap lap
            in ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
                const <StoredLap>[])
          if (lap.isRaced && (samples[lap.lapNumber] ?? 0) >= 2) lap.lapNumber,
      ]..sort();
    }, name: 'playableLaps');

/// The mini-sector colouring for one lap's playback, against every other timed
/// lap of the session.
final AutoDisposeFutureProviderFamily<LapPlaybackAnalysis, LapKey>
lapPlaybackAnalysisProvider = FutureProvider.autoDispose
    .family<LapPlaybackAnalysis, LapKey>((Ref ref, LapKey key) async {
      holdSaved(ref, <ProviderListenable<Object?>>[
        sessionLapsProvider(key.sessionId),
      ]);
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
        final List<StoredSample> samples = await ref.watch(
          sessionLapSamplesProvider((
            sessionId: key.sessionId,
            lapNumber: lap.lapNumber,
          )).future,
        );
        if (samples.isEmpty) continue;
        others.add(LapAnalysis.miniSectorsFor(samples));
      }

      return (
        tones: LapAnalysis.miniSectorTones(current: current, otherLaps: others),
      );
    }, name: 'lapPlaybackAnalysis');
