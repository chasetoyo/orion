import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/models/driver_history.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/api/shared_session_id.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/session_store.dart';
import '../../../services/database/stored_session.dart';
import '../../sharing/application/shared_session.dart';
import 'session_sync_controller.dart';
import 'sessions_providers.dart';

/// One thing the server can say about a session: how to ask, what to save the
/// answer under, and how to read it back.
@immutable
class SavedPiece<T> {
  const SavedPiece(
    this.key,
    this.fetch,
    this.decode, {
    this.alwaysRefresh = false,
  });

  final String key;

  /// Asks the server, handing the answer's JSON to `onBody`.
  final Future<Result<Object?>> Function(
    SessionsApi api,
    String ownerId,
    BodySink onBody,
  )
  fetch;

  final T Function(String ownerId, Object? body) decode;

  /// For an answer that other sessions can change, which this session's own
  /// analysis time says nothing about.
  final bool alwaysRefresh;
}

final SavedPiece<List<StoredLap>> lapsPiece = SavedPiece<List<StoredLap>>(
  'laps',
  (SessionsApi api, String id, BodySink onBody) => api.laps(id, onBody: onBody),
  (String id, Object? body) => <StoredLap>[
    if (body is List<Object?>)
      for (final Object? lap in body)
        if (lap is Map<String, Object?>)
          StoredLap.fromApi(ApiLap.fromJson(lap)),
  ]..sort((StoredLap a, StoredLap b) => a.lapNumber.compareTo(b.lapNumber)),
);

final SavedPiece<List<StoredSample>> telemetryPiece =
    SavedPiece<List<StoredSample>>(
      'telemetry',
      (SessionsApi api, String id, BodySink onBody) =>
          api.telemetry(id, onBody: onBody),
      (String id, Object? body) =>
          StoredSample.fromColumns(id, body! as Map<String, Object?>),
    );

final SavedPiece<ApiSessionGg> ggPiece = SavedPiece<ApiSessionGg>(
  'gg',
  (SessionsApi api, String id, BodySink onBody) => api.gg(id, onBody: onBody),
  _object(ApiSessionGg.fromJson),
);

final SavedPiece<ApiSessionSegments> segmentsPiece =
    SavedPiece<ApiSessionSegments>(
      'segments',
      (SessionsApi api, String id, BodySink onBody) =>
          api.segments(id, onBody: onBody),
      _object(ApiSessionSegments.fromJson),
    );

final SavedPiece<ApiSessionOpportunities> opportunitiesPiece =
    SavedPiece<ApiSessionOpportunities>(
      'opportunities',
      (SessionsApi api, String id, BodySink onBody) =>
          api.opportunities(id, onBody: onBody),
      _object(ApiSessionOpportunities.fromJson),
    );

final SavedPiece<ApiSessionCorners> cornersPiece =
    SavedPiece<ApiSessionCorners>(
      'corners',
      (SessionsApi api, String id, BodySink onBody) =>
          api.corners(id, onBody: onBody),
      _object(ApiSessionCorners.fromJson),
    );

/// Enough for the summary hero, the larger of the two places it is drawn.
const int _routePoints = 300;

/// A free drive's outline. Separate from the telemetry, because a list row
/// shows it for drives nobody has opened.
final SavedPiece<ApiSessionTrace> routePiece = SavedPiece<ApiSessionTrace>(
  'route',
  (SessionsApi api, String id, BodySink onBody) =>
      api.trace(id, points: _routePoints, onBody: onBody),
  _object(ApiSessionTrace.fromJson),
);

/// One lap comparison. Saved as it is viewed: there is one for every pair of
/// laps, too many to fetch ahead.
SavedPiece<ApiSessionDelta> deltaPiece({
  int? lap,
  DeltaSource? reference,
  int? referenceLap,
}) => SavedPiece<ApiSessionDelta>(
  'delta:${lap ?? 'last'}:${referenceLap ?? reference?.apiValue ?? 'default'}',
  (SessionsApi api, String id, BodySink onBody) => api.delta(
    id,
    lap: lap,
    reference: reference,
    referenceLap: referenceLap,
    onBody: onBody,
  ),
  _object(ApiSessionDelta.fromJson),
  alwaysRefresh: reference == DeltaSource.personalBest,
);

/// Pace over time at one layout, saved under the layout's id.
SavedPiece<ApiProgress> progressPiece(String? vehicleId) =>
    SavedPiece<ApiProgress>(
      'progress:${vehicleId ?? 'all'}',
      (SessionsApi api, String configId, BodySink onBody) => api.progress(
        trackConfigId: configId,
        vehicleId: vehicleId,
        onBody: onBody,
      ),
      _object(ApiProgress.fromJson),
      alwaysRefresh: true,
    );

T Function(String, Object?) _object<T>(
  T Function(Map<String, Object?> json) fromJson,
) =>
    (String _, Object? body) => fromJson(body! as Map<String, Object?>);

/// Reads what the phone has saved about sessions, and fills in what it hasn't.
///
/// The phone's copy is always shown first. The network is asked only for an
/// answer that is missing or that the server has worked out again since.
class SavedSessionData {
  SavedSessionData(this._store, this._api, {this.onMissing});

  final SavedSessions _store;
  final SessionsApi _api;

  /// Told when the server says that something about a session isn't there.
  final void Function(String ownerId)? onMissing;

  /// Requests under way, so a screen and [download] wanting the same answer
  /// share one.
  final Map<(String, String), Future<Result<Object?>>> _inFlight =
      <(String, String), Future<Result<Object?>>>{};

  final Set<String> _downloading = <String>{};

  /// Requests the server answered with an error, and when.
  ///
  /// A list row asks for its route each time it scrolls into view, so without
  /// this a server in trouble would get a request for every pass.
  final Map<(String, String), (DateTime, AppFailure)> _refused =
      <(String, String), (DateTime, AppFailure)>{};

  static const Duration _refusedFor = Duration(seconds: 10);

  /// Lets [ownerId]'s failed requests go out again now, for a driver who asked
  /// or a sync that found the server well.
  void forgetFailures(String ownerId) =>
      _refused.removeWhere(((String, String) key, _) => key.$1 == ownerId);

  /// The saved answer, then a newer one if there is one to be had. A failure
  /// is only thrown when nothing is saved.
  Stream<T> watch<T>(String ownerId, SavedPiece<T> piece) async* {
    final SavedResponse? saved = await _store.savedResponse(ownerId, piece.key);
    if (saved != null) {
      yield piece.decode(ownerId, saved.body);
      if (!piece.alwaysRefresh &&
          _isCurrent(await _store.sessionById(ownerId), saved.computedAt)) {
        return;
      }
    }
    switch (await _refresh(ownerId, piece)) {
      case Ok<Object?>(value: final Object? body):
        yield piece.decode(ownerId, body);
      case Err<Object?>(:final AppFailure failure):
        if (saved == null) throw failure;
    }
  }

  /// Saves everything a session's screens show, so the ones nobody has opened
  /// yet work without a signal too.
  ///
  /// Two requests at a time, and it carries on if the driver leaves. Whatever
  /// fails is left for the next time the session is opened.
  Future<void> download(String sessionId) async {
    if (!_downloading.add(sessionId)) return;
    try {
      final StoredSession? session = await _store.sessionById(sessionId);
      // Until the server has analysed it, anything saved would be replaced.
      if (session?.summary?.computedAt == null) return;
      final Map<String, DateTime?> saved = await _store.savedKeys(sessionId);
      final Iterator<SavedPiece<Object?>> missing =
          <SavedPiece<Object?>>[
            lapsPiece,
            telemetryPiece,
            if (session!.isFreeDrive)
              routePiece
            else ...<SavedPiece<Object?>>[
              ggPiece,
              segmentsPiece,
              opportunitiesPiece,
              cornersPiece,
            ],
          ].where((SavedPiece<Object?> piece) {
            return !saved.containsKey(piece.key) ||
                !_isCurrent(session, saved[piece.key]);
          }).iterator;

      Future<void> lane() async {
        while (missing.moveNext()) {
          // Taken before the wait: the other lane moves the iterator on.
          final SavedPiece<Object?> piece = missing.current;
          // Deleted, or signed out of, since the last one.
          if (await _store.sessionById(sessionId) == null) return;
          await _refresh(sessionId, piece);
        }
      }

      await Future.wait(<Future<void>>[lane(), lane()]);
    } catch (error) {
      debugPrint('Orion: could not save a session for offline use: $error');
    } finally {
      _downloading.remove(sessionId);
    }
  }

  static bool _isCurrent(StoredSession? session, DateTime? computedAt) {
    if (session == null) return true;
    // Still being analysed: samples may be arriving and laps being judged.
    if (session.summaryStatus == SummaryStatus.pending ||
        session.summaryStatus == SummaryStatus.processing) {
      return false;
    }
    final DateTime? latest = session.summary?.computedAt;
    return latest == null || computedAt == null
        ? latest == computedAt
        : latest.isAtSameMomentAs(computedAt);
  }

  Future<Result<Object?>> _refresh(String ownerId, SavedPiece<Object?> piece) {
    final (String, String) request = (ownerId, piece.key);
    if (_refused[request] case (
      final DateTime at,
      final AppFailure failure,
    ) when DateTime.now().difference(at) < _refusedFor) {
      return Future<Result<Object?>>.value(Err<Object?>(failure));
    }
    return _inFlight[request] ??= _fetch(ownerId, piece).whenComplete(() {
      // A block, so the removed future is not returned and waited for.
      _inFlight.remove(request);
    });
  }

  Future<Result<Object?>> _fetch(
    String ownerId,
    SavedPiece<Object?> piece,
  ) async {
    // Read before asking: if the session is analysed again meanwhile, the
    // older time leaves this answer marked outdated rather than wrongly new.
    final StoredSession? session = await _store.sessionById(ownerId);
    Object? body;
    final Result<Object?> result = await piece.fetch(
      _api,
      ownerId,
      (Object? json) => body = json,
    );
    if (result case Err<Object?>(:final AppFailure failure)) {
      if (failure is! ConnectionFailure) {
        _refused[(ownerId, piece.key)] = (DateTime.now(), failure);
      }
      if (failure is NotFoundFailure || failure.cause is NotFoundFailure) {
        onMissing?.call(ownerId);
      }
      return Err<Object?>(failure);
    }
    // Deleted, or signed out of, while the answer was on its way.
    final bool gone =
        session != null && await _store.sessionById(ownerId) == null;
    if (!gone) {
      await _store.saveResponse(
        ownerId,
        piece.key,
        body,
        computedAt: session?.summary?.computedAt,
      );
    }
    return Ok<Object?>(body);
  }
}

final Provider<SavedSessionData> savedSessionDataProvider =
    Provider<SavedSessionData>(
      (Ref ref) => SavedSessionData(
        ref.watch(sessionStoreProvider),
        ref.watch(sessionsApiProvider),
      ),
      name: 'savedSessionData',
    );

/// The same for other drivers' sessions, over a copy that is only in memory.
final Provider<SavedSessionData> _sharedSessionDataProvider =
    Provider<SavedSessionData>(
      (Ref ref) => SavedSessionData(
        ref.watch(sharedSessionCacheProvider),
        ref.watch(sessionsApiProvider),
        // A piece can be missing on its own. Only the session's own answer says
        // whether it can still be opened.
        onMissing: (String id) {
          if (!ref.exists(sharedSessionProvider(id))) return;
          unawaited(ref.read(sharedSessionProvider(id).notifier).check());
        },
      ),
      name: 'sharedSessionData',
    );

/// Where [sessionId]'s answers are kept.
Provider<SavedSessionData> savedSessionDataFor(String sessionId) =>
    SharedSessionId.matches(sessionId)
    ? _sharedSessionDataProvider
    : savedSessionDataProvider;

/// [piece] for a session, for a provider to return.
///
/// Read again when a sync finds the session analysed anew, and after the next
/// good sync if it failed, so a screen opened offline fills in once back
/// online.
Stream<T> watchSaved<T>(Ref ref, String sessionId, SavedPiece<T> piece) {
  bool failed = false;
  ref
    ..listen(
      sessionByIdProvider(sessionId).select(
        (AsyncValue<StoredSession?> s) =>
            (known: s.hasValue, computedAt: s.valueOrNull?.summary?.computedAt),
      ),
      (
        ({bool known, DateTime? computedAt})? before,
        ({bool known, DateTime? computedAt}) after,
      ) {
        if ((before?.known ?? false) &&
            before!.computedAt != after.computedAt) {
          ref.invalidateSelf();
        }
      },
    )
    ..listen(sessionSyncControllerProvider, (
      SessionSyncState? before,
      SessionSyncState after,
    ) {
      final bool synced =
          (before?.isSyncing ?? false) &&
          !after.isSyncing &&
          after.failure == null;
      if (failed && synced) {
        ref.read(savedSessionDataFor(sessionId)).forgetFailures(sessionId);
        ref.invalidateSelf();
      }
    });
  final Stream<T> answers = ref
      .watch(savedSessionDataFor(sessionId))
      .watch(sessionId, piece);
  return answers.handleError((Object error, StackTrace stackTrace) {
    failed = true;
    Error.throwWithStackTrace(error, stackTrace);
  });
}

/// Keeps [answers] alive while the provider holding [ref] works.
///
/// For one that waits for something before it watches a saved answer. Each time
/// it starts over, nothing is watching that answer until the wait ends, so it
/// is dropped and read again. While the session is being analysed, reading
/// again asks the server again, and the reply starts the provider over: a
/// request loop. Call it before the first `await`.
void holdSaved(Ref ref, List<ProviderListenable<Object?>> answers) {
  for (final ProviderListenable<Object?> answer in answers) {
    ref.listen<Object?>(answer, (_, _) {});
  }
}

/// Saves a session for offline use while its summary is on screen, once its
/// full scores are in and again whenever they are replaced.
final AutoDisposeProviderFamily<void, String> sessionDownloadProvider = Provider
    .autoDispose
    .family<void, String>((Ref ref, String sessionId) {
      // Another driver's is read as it is looked at, and never kept.
      if (SharedSessionId.matches(sessionId)) return;
      final bool ready = ref.watch(
        sessionByIdProvider(sessionId).select(
          (AsyncValue<StoredSession?> s) =>
              s.valueOrNull?.summary?.isDetailed ?? false,
        ),
      );
      if (!ready) return;
      unawaited(ref.read(savedSessionDataProvider).download(sessionId));
    }, name: 'sessionDownload');
