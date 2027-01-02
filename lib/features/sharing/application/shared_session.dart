import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/models/api_shared_session.dart';
import '../../../services/api/shared_session_id.dart';
import '../../../services/api/sharing_api.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/database/session_store.dart';
import '../../../services/database/stored_session.dart';
import 'drivers.dart';
import 'shared_layouts.dart';

/// Another driver's session, as it is being looked at.
@immutable
class SharedSession {
  const SharedSession({
    required this.driver,
    required this.session,
    required this.sharedWithYou,
  });

  final ApiDriver driver;

  /// In the shape the session screens read, under a `SharedSessionId`.
  final StoredSession session;

  final bool sharedWithYou;
}

/// Other drivers' sessions, held only while one is open.
///
/// **Nothing here is written to the phone.** A session can be taken back at any
/// moment, and a copy on somebody else's phone would outlive that.
class SharedSessionCache implements SavedSessions {
  final Map<String, StoredSession> _sessions = <String, StoredSession>{};
  final Map<String, Map<String, SavedResponse>> _answers =
      <String, Map<String, SavedResponse>>{};
  final StreamController<String> _changed = StreamController<String>.broadcast(
    sync: true,
  );

  /// The ids whose summary just arrived.
  Stream<String> get summarised => _changed.stream;

  void put(StoredSession session) => _sessions[session.id] = session;

  void drop(String id) {
    _sessions.remove(id);
    _answers.remove(id);
  }

  void dispose() => unawaited(_changed.close());

  StoredSession? peek(String id) => _sessions[id];

  @override
  Future<StoredSession?> sessionById(String id) async => _sessions[id];

  @override
  Future<void> upsertSummary(
    String sessionId,
    ApiSessionSummary summary,
  ) async {
    final StoredSession? session = _sessions[sessionId];
    if (session == null) return;
    _sessions[sessionId] = _withSummary(
      session,
      StoredSessionSummary.fromApi(summary),
    );
    _changed.add(sessionId);
  }

  @override
  Future<SavedResponse?> savedResponse(String ownerId, String key) async =>
      _answers[ownerId]?[key];

  @override
  Future<Map<String, DateTime?>> savedKeys(String ownerId) async =>
      <String, DateTime?>{
        for (final MapEntry<String, SavedResponse> answer
            in (_answers[ownerId] ?? const <String, SavedResponse>{}).entries)
          answer.key: answer.value.computedAt,
      };

  @override
  Future<void> saveResponse(
    String ownerId,
    String key,
    Object? body, {
    DateTime? computedAt,
  }) async {
    // Closed while the answer was on its way.
    if (!_sessions.containsKey(ownerId)) return;
    (_answers[ownerId] ??= <String, SavedResponse>{})[key] = (
      body: body,
      computedAt: computedAt,
    );
  }
}

StoredSession _withSummary(
  StoredSession session,
  StoredSessionSummary? summary,
) => StoredSession(
  id: session.id,
  userId: session.userId,
  trackConfigId: session.trackConfigId,
  status: session.status,
  sessionType: session.sessionType,
  summaryStatus: session.summaryStatus,
  startedAt: session.startedAt,
  endedAt: session.endedAt,
  trackName: session.trackName,
  configName: session.configName,
  summary: summary,
);

final Provider<SharedSessionCache> sharedSessionCacheProvider =
    Provider<SharedSessionCache>((Ref ref) {
      // Another account starts with none of this one's.
      ref.watch(currentUserProvider.select((AuthUser? user) => user?.id));
      final SharedSessionCache cache = SharedSessionCache();
      ref.onDispose(cache.dispose);
      return cache;
    }, name: 'sharedSessionCache');

/// A list row as the screens read it.
StoredSession sharedSessionFrom(
  ApiSharedSession session,
  ApiSharedLayout? layout,
) => StoredSession(
  id: SharedSessionId.of(session.id),
  userId: session.driver.id,
  trackConfigId: session.trackConfigId,
  status: session.status,
  sessionType: session.sessionType,
  summaryStatus: session.summaryStatus,
  startedAt: session.startedAt,
  endedAt: session.endedAt,
  trackName: layout?.trackName,
  configName: layout?.name,
  summary: switch (session.summary) {
    final ApiSessionSummaryBrief brief => StoredSessionSummary.fromBrief(brief),
    null => null,
  },
);

/// One of another driver's sessions, kept true while it is on screen.
///
/// Its driver can make it private, delete it, or delete their account while it
/// is being read. So it is asked about again every [interval], whenever the app
/// comes back to the front, and as soon as any part of it turns out to be
/// missing. An answer of "not found" ends in a [NotFoundFailure] here, which
/// closes everything that was open over it. Losing signal doesn't.
class SharedSessionController
    extends AutoDisposeFamilyAsyncNotifier<SharedSession, String> {
  static const Duration interval = Duration(seconds: 30);

  Future<void>? _checking;
  bool _disposed = false;

  SharedSessionCache get _cache => ref.read(sharedSessionCacheProvider);

  @override
  FutureOr<SharedSession> build(String arg) {
    final SharedSessionCache cache = ref.watch(sharedSessionCacheProvider);
    _disposed = false;
    _checking = null;
    final StreamSubscription<String> summaries = cache.summarised.listen((
      String id,
    ) {
      if (id == arg) _adoptSummary();
    });
    final Timer timer = Timer.periodic(interval, (_) => unawaited(check()));
    final AppLifecycleListener lifecycle = AppLifecycleListener(
      onResume: () => unawaited(check()),
    );
    ref.onDispose(() {
      _disposed = true;
      unawaited(summaries.cancel());
      timer.cancel();
      lifecycle.dispose();
      cache.drop(arg);
    });

    // The row that was tapped, so the page doesn't open empty. Checked all the
    // same: the list may be from before something changed.
    final SharedSession? row = ref.read(openedRowsProvider)[arg];
    if (row != null) {
      cache.put(row.session);
      scheduleMicrotask(() => unawaited(check()));
      return row;
    }
    return _fetch();
  }

  /// Asks the server whether this can still be opened, and for what changed.
  Future<void> check() => _checking ??= _check().whenComplete(() {
    _checking = null;
  });

  Future<void> _check() async {
    // Already gone, or the first answer is still on its way.
    if (_disposed || !state.hasValue || state.hasError) return;
    try {
      final SharedSession now = await _fetch();
      if (!_disposed) state = AsyncData<SharedSession>(now);
    } on NotFoundFailure catch (failure, stackTrace) {
      if (_disposed) return;
      _cache.drop(arg);
      ref.read(openedRowsProvider).remove(arg);
      state = AsyncError<SharedSession>(failure, stackTrace);
    } on AppFailure {
      // No answer says nothing about the session.
    }
  }

  Future<SharedSession> _fetch() async {
    final ApiSharedSessionPage page = switch (await ref
        .read(sharingApiProvider)
        .sharedSession(arg)) {
      Ok<ApiSharedSessionPage>(:final ApiSharedSessionPage value) => value,
      Err<ApiSharedSessionPage>(:final AppFailure failure) => throw failure,
    };
    final ApiSharedSession session = page.sessions.single;
    if (!_disposed) {
      ref.read(sharedLayoutsProvider.notifier).add(page.layouts);
      ref.read(driversProvider.notifier).adopt(<ApiDriver>[session.driver]);
    }
    final StoredSession fresh = sharedSessionFrom(
      session,
      page.layouts.firstOrNull,
    );
    final StoredSession merged = _withSummary(
      fresh,
      _newer(_cache.peek(arg)?.summary, fresh.summary),
    );
    if (!_disposed) _cache.put(merged);
    return SharedSession(
      driver: session.driver,
      session: merged,
      sharedWithYou: session.sharedWithYou,
    );
  }

  /// The full analysis already here, unless the server has worked out another
  /// since. Then it is marked outdated, and the summary screen fetches the new
  /// one.
  static StoredSessionSummary? _newer(
    StoredSessionSummary? held,
    StoredSessionSummary? brief,
  ) {
    if (held == null || !held.isDetailed || brief == null) return brief;
    final DateTime? a = held.computedAt;
    final DateTime? b = brief.computedAt;
    final bool same = a == null || b == null || a.isAtSameMomentAs(b);
    return same ? held : brief;
  }

  void _adoptSummary() {
    final StoredSession? session = _cache.peek(arg);
    final SharedSession? shown = state.valueOrNull;
    if (_disposed || session == null || shown == null || state.hasError) return;
    state = AsyncData<SharedSession>(
      SharedSession(
        driver: shown.driver,
        session: session,
        sharedWithYou: shown.sharedWithYou,
      ),
    );
  }

  /// Takes a session shared by name off this driver's list.
  Future<AppFailure?> leave() async {
    final VoidResult left = await ref.read(sharingApiProvider).leave(arg);
    return left.failureOrNull;
  }
}

final AutoDisposeAsyncNotifierProviderFamily<
  SharedSessionController,
  SharedSession,
  String
>
sharedSessionProvider = AsyncNotifierProvider.autoDispose
    .family<SharedSessionController, SharedSession, String>(
      SharedSessionController.new,
      name: 'sharedSession',
    );

/// The list row behind each shared session that was opened from one. Filled by
/// whatever opens it, and read once.
final Provider<Map<String, SharedSession>> openedRowsProvider =
    Provider<Map<String, SharedSession>>((Ref ref) {
      ref.watch(currentUserProvider.select((AuthUser? user) => user?.id));
      return <String, SharedSession>{};
    }, name: 'openedRows');
