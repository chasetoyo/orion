import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../api/models/api_session.dart';
import '../../api/models/session_scoring.dart';
import '../session_store.dart';
import '../stored_session.dart';
import 'app_database.dart';

/// [SessionStore] backed by drift.
///
/// One of the files allowed to import `package:drift`. Everything drift-shaped
/// — companions, joins, row classes — is converted here into the app's own
/// [StoredSession].
class DriftSessionStore implements SessionStore {
  const DriftSessionStore(this._db);

  final AppDatabase _db;

  @override
  Future<void> upsertSessions(List<ApiSession> sessions) async {
    if (sessions.isEmpty) return;

    await _db.transaction(() async {
      // insertOrReplace, not insertOnConflictUpdate: offset pagination can hand
      // back the same row twice across a sync, and an incremental sync
      // re-delivers rows on purpose, so a duplicate must not abort the whole
      // thing — same reasoning as tracks.
      await _db.batch((Batch batch) {
        batch.insertAll(
          _db.sessionRows,
          sessions.map(_sessionCompanion),
          mode: InsertMode.insertOrReplace,
        );
      });
      await _writeBriefs(sessions);
    });
  }

  @override
  Future<void> replaceAll(List<ApiSession> sessions) async {
    final Set<String> live = <String>{
      for (final ApiSession session in sessions) session.id,
    };
    await _db.transaction(() async {
      for (final SessionRow row in await _db.select(_db.sessionRows).get()) {
        if (!live.contains(row.id)) await _deleteRows(row.id);
      }
      await _db.delete(_db.sessionRows).go();
      await _db.batch((Batch batch) {
        batch.insertAll(
          _db.sessionRows,
          sessions.map(_sessionCompanion),
          mode: InsertMode.insertOrReplace,
        );
      });
      await _writeBriefs(sessions);
    });
  }

  /// Writes the card projection each listed session carries.
  ///
  /// Every one of these is an upsert whose update clause names only the six
  /// projected columns — never `detailed`, and never the summary's own id. A
  /// session whose full analysis is already cached therefore keeps it: the
  /// projection refreshes the numbers a row renders and touches nothing else.
  /// Were `detailed` in that clause, every sync would quietly demote every
  /// cached scorecard and the summary screen would re-fetch each one.
  Future<void> _writeBriefs(List<ApiSession> sessions) async {
    for (final ApiSession session in sessions) {
      final ApiSessionSummaryBrief? brief = session.summary;
      if (brief == null) continue;

      final SessionSummaryRow? cached =
          await (_db.select(_db.sessionSummaryRows)..where(
                ($SessionSummaryRowsTable r) => r.sessionId.equals(session.id),
              ))
              .getSingleOrNull();
      final bool stale =
          cached != null && _recomputed(cached.computedAt, brief.computedAt);

      final ScoreReasons reasons = decodeScoreReasons(cached?.scoreReasons)
          .withOverall(
            overall: brief.scoreOverall,
            reason: brief.scoreOverallReason,
          );

      await _db
          .into(_db.sessionSummaryRows)
          .insert(
            _briefCompanion(
              session.id,
              brief,
              reasons,
              detailed: false,
            ).copyWith(computedAt: Value<DateTime?>(brief.computedAt)),
            onConflict: DoUpdate<$SessionSummaryRowsTable, SessionSummaryRow>(
              (_) => stale
                  // Re-scored on the server: the cached sub-scores, reasons
                  // and pace reference are the old ones, so the row is
                  // demoted to a brief and the summary screen fetches it
                  // again the next time it is shown.
                  ? _briefCompanion(
                      session.id,
                      brief,
                      reasons,
                      detailed: false,
                    ).copyWith(computedAt: Value<DateTime?>(brief.computedAt))
                  : _briefCompanion(session.id, brief, reasons),
            ),
          );
    }
  }

  /// Whether the server's [incoming] stamp says the cached figures, stamped
  /// [cached], were computed again since. Compared to the second, which is the
  /// resolution the cache stores; a brief without a stamp (an older Perseus)
  /// never invalidates anything.
  static bool _recomputed(DateTime? cached, DateTime? incoming) {
    if (incoming == null) return false;
    if (cached == null) return true;
    return cached.toUtc().millisecondsSinceEpoch ~/ 1000 !=
        incoming.toUtc().millisecondsSinceEpoch ~/ 1000;
  }

  @override
  Future<void> upsertSummary(String sessionId, ApiSessionSummary summary) {
    return _db.transaction(() async {
      await _db
          .into(_db.sessionSummaryRows)
          .insertOnConflictUpdate(_summaryCompanion(sessionId, summary));
      // The list was read while this was being worked out. Left alone, the
      // session would count as unfinished until the next sync.
      await (_db.update(_db.sessionRows)..where(
            ($SessionRowsTable s) =>
                s.id.equals(sessionId) &
                s.summaryStatus.isIn(<String>[
                  SummaryStatus.pending.apiValue,
                  SummaryStatus.processing.apiValue,
                ]),
          ))
          .write(
            SessionRowsCompanion(
              summaryStatus: Value<String?>(SummaryStatus.ready.apiValue),
            ),
          );
    });
  }

  @override
  Future<SavedResponse?> savedResponse(String ownerId, String key) async {
    final SavedResponseRow? row =
        await (_db.select(_db.savedResponseRows)..where(
              ($SavedResponseRowsTable r) =>
                  r.ownerId.equals(ownerId) & r.key.equals(key),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    final Uint8List packed = row.body;
    return (
      // Telemetry is megabytes of JSON, long enough to drop frames.
      body: packed.length < _isolateBytes
          ? _unpack(packed)
          : await _unpackAway(packed),
      computedAt: row.computedAt?.toUtc(),
    );
  }

  @override
  Future<Map<String, DateTime?>> savedKeys(String ownerId) async {
    final $SavedResponseRowsTable t = _db.savedResponseRows;
    final List<TypedResult> rows =
        await (_db.selectOnly(t)
              ..addColumns(<Expression<Object>>[t.key, t.computedAt])
              ..where(t.ownerId.equals(ownerId)))
            .get();
    return <String, DateTime?>{
      for (final TypedResult row in rows)
        row.read(t.key)!: row.read(t.computedAt)?.toUtc(),
    };
  }

  @override
  Future<void> saveResponse(
    String ownerId,
    String key,
    Object? body, {
    DateTime? computedAt,
  }) async {
    final Uint8List packed = await _packAway(body);
    await _db
        .into(_db.savedResponseRows)
        .insertOnConflictUpdate(
          SavedResponseRowsCompanion.insert(
            ownerId: ownerId,
            key: key,
            computedAt: Value<DateTime?>(computedAt),
            body: packed,
          ),
        );
  }

  static const int _isolateBytes = 16 * 1024;

  // Static, so the closure sent across carries nothing but its argument.
  static Future<Object?> _unpackAway(Uint8List packed) =>
      Isolate.run(() => _unpack(packed));

  static Future<Uint8List> _packAway(Object? body) =>
      Isolate.run(() => _pack(body));

  static Uint8List _pack(Object? body) =>
      Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode(body))));

  static Object? _unpack(Uint8List packed) =>
      jsonDecode(utf8.decode(gzip.decode(packed)));

  /// `SessionRows ⟕ SessionSummaryRows ⟕ TrackConfigRows ⟕ TrackRows`, so a
  /// card's track name and score come from one query, not a request per row.
  ///
  /// Unlike the tracks join, this one needs no grouping step: a session has at
  /// most one summary (keyed by `sessionId`), at most one config (its own
  /// `trackConfigId`), and that config points at exactly one track, so every
  /// result row is already one full session — no `Map`-and-collect required.
  JoinedSelectStatement<HasResultSet, dynamic> _sessionQuery() {
    return _db.select(_db.sessionRows).join(<Join<HasResultSet, dynamic>>[
      leftOuterJoin(
        _db.sessionSummaryRows,
        _db.sessionSummaryRows.sessionId.equalsExp(_db.sessionRows.id),
      ),
      leftOuterJoin(
        _db.trackConfigRows,
        _db.trackConfigRows.id.equalsExp(_db.sessionRows.trackConfigId),
      ),
      leftOuterJoin(
        _db.trackRows,
        _db.trackRows.id.equalsExp(_db.trackConfigRows.trackId),
      ),
    ]);
  }

  @override
  Stream<List<StoredSession>> watchSessions() =>
      _sessionQuery().watch().map(_assembleJoined);

  @override
  Future<StoredSession?> sessionById(String id) async {
    final List<StoredSession> sessions = _assembleJoined(
      await (_sessionQuery()..where(_db.sessionRows.id.equals(id))).get(),
    );
    return sessions.isEmpty ? null : sessions.first;
  }

  List<StoredSession> _assembleJoined(List<TypedResult> results) {
    return <StoredSession>[
      for (final TypedResult result in results)
        _toStoredSession(
          result.readTable(_db.sessionRows),
          result.readTableOrNull(_db.sessionSummaryRows),
          result.readTableOrNull(_db.trackConfigRows),
          result.readTableOrNull(_db.trackRows),
        ),
    ];
  }

  @override
  Future<int> count() async {
    final Expression<int> total = _db.sessionRows.id.count();
    final TypedResult row = await (_db.selectOnly(
      _db.sessionRows,
    )..addColumns(<Expression<Object>>[total])).getSingle();
    return row.read(total) ?? 0;
  }

  @override
  Future<void> deleteSession(String id) async {
    // Children first, in one transaction: a crash between statements must not
    // leave saved data orphaned against a session row that is gone.
    await _db.transaction(() => _deleteRows(id));
  }

  Future<void> _deleteRows(String id) async {
    await (_db.delete(
      _db.savedResponseRows,
    )..where(($SavedResponseRowsTable r) => r.ownerId.equals(id))).go();
    await (_db.delete(
      _db.sessionSummaryRows,
    )..where(($SessionSummaryRowsTable r) => r.sessionId.equals(id))).go();
    await (_db.delete(
      _db.sessionRows,
    )..where(($SessionRowsTable r) => r.id.equals(id))).go();
  }

  @override
  Future<void> applyChanges(
    List<ApiSession> upserts,
    List<String> deletedIds,
  ) async {
    if (upserts.isEmpty && deletedIds.isEmpty) return;
    await _db.transaction(() async {
      for (final String id in deletedIds) {
        await _deleteRows(id);
      }
      if (upserts.isEmpty) return;
      await _db.batch((Batch batch) {
        batch.insertAll(
          _db.sessionRows,
          upserts.map(_sessionCompanion),
          mode: InsertMode.insertOrReplace,
        );
      });
      await _writeBriefs(upserts);
    });
  }

  @override
  Future<void> clear() async {
    await _db.transaction(() async {
      await _db.delete(_db.savedResponseRows).go();
      await _db.delete(_db.sessionSummaryRows).go();
      await _db.delete(_db.sessionRows).go();
    });
  }

  StoredSession _toStoredSession(
    SessionRow session,
    SessionSummaryRow? summaryRow,
    TrackConfigRow? config,
    TrackRow? track,
  ) {
    return StoredSession(
      id: session.id,
      userId: session.userId,
      trackConfigId: session.trackConfigId,
      status: SessionStatus.fromApi(session.status),
      sessionType: SessionType.fromApi(session.sessionType),
      isPersonalBest: session.isPersonalBest,
      visibility: SessionVisibility.fromApi(session.visibility),
      summaryStatus: SummaryStatus.fromApi(session.summaryStatus),
      summaryAttempts: session.summaryAttempts,
      // SQLite has no timezone; drift hands back local time.
      startedAt: session.startedAt?.toUtc(),
      endedAt: session.endedAt?.toUtc(),
      createdAt: session.createdAt?.toUtc(),
      updatedAt: session.updatedAt?.toUtc(),
      trackName: track?.name,
      configName: config?.name,
      summary: summaryRow == null
          ? null
          : StoredSessionSummary(
              isDetailed: summaryRow.detailed,
              // Only the full analysis has an id, so a row with one that is no
              // longer marked detailed was demoted by a re-score.
              isOutdated: !summaryRow.detailed && summaryRow.id != null,
              bestLapMs: summaryRow.bestLapMs,
              avgLapMs: summaryRow.avgLapMs,
              lapCount: summaryRow.lapCount,
              totalTimeMs: summaryRow.totalTimeMs,
              topSpeedMph: summaryRow.topSpeedMph,
              topAccelG: summaryRow.topAccelG,
              totalDistanceM: summaryRow.totalDistanceM,
              durationMs: summaryRow.durationMs,
              avgSpeedMph: summaryRow.avgSpeedMph,
              maxLatG: summaryRow.maxLatG,
              maxLongG: summaryRow.maxLongG,
              peakG: summaryRow.peakG,
              scoreVersion: summaryRow.scoreVersion,
              scorePace: summaryRow.scorePace,
              scoreConsistency: summaryRow.scoreConsistency,
              scoreControl: summaryRow.scoreControl,
              scoreExecution: summaryRow.scoreExecution,
              controlGripScore: summaryRow.controlGripScore,
              controlSmoothScore: summaryRow.controlSmoothScore,
              scoreImprovement: summaryRow.scoreImprovement,
              scoreOverall: summaryRow.scoreOverall,
              scoreConfidence: summaryRow.scoreConfidence,
              scoreReasons: decodeScoreReasons(summaryRow.scoreReasons),
              paceReferenceMs: summaryRow.paceReferenceMs,
              paceReferenceSource: PaceReferenceSource.fromApi(
                summaryRow.paceReferenceSource,
              ),
              theoreticalBestMs: summaryRow.theoreticalBestMs,
              cleanLapCount: summaryRow.cleanLapCount,
              segmentCount: summaryRow.segmentCount,
              segmentSource: SegmentSource.fromApi(summaryRow.segmentSource),
              cornerCount: summaryRow.cornerCount,
              traceChannels: _decodeStrings(summaryRow.traceChannels),
              computedAt: summaryRow.computedAt?.toUtc(),
            ),
    );
  }

  SessionRowsCompanion _sessionCompanion(ApiSession session) {
    return SessionRowsCompanion.insert(
      id: session.id,
      userId: session.userId,
      trackConfigId: Value<String?>(session.trackConfigId),
      status: Value<String?>(session.status?.apiValue),
      sessionType: Value<String?>(session.sessionType?.apiValue),
      isPersonalBest: Value<bool>(session.isPersonalBest),
      visibility: Value<String?>(session.visibility?.apiValue),
      summaryStatus: Value<String?>(session.summaryStatus?.apiValue),
      summaryAttempts: Value<int?>(session.summaryAttempts),
      startedAt: Value<DateTime?>(session.startedAt),
      endedAt: Value<DateTime?>(session.endedAt),
      createdAt: Value<DateTime?>(session.createdAt),
      updatedAt: Value<DateTime?>(session.updatedAt),
    );
  }

  /// The card projection's six columns and the merged [reasons], and nothing
  /// else.
  ///
  /// Every other field is left [Value.absent], which is what keeps a brief
  /// write additive: drift names only the present columns in both the INSERT
  /// and the ON CONFLICT clause, so the sub-scores and pace reference
  /// of a detailed row survive untouched. [detailed] is passed only on the
  /// insert path — omitting it from the update is the whole trick.
  SessionSummaryRowsCompanion _briefCompanion(
    String sessionId,
    ApiSessionSummaryBrief brief,
    ScoreReasons reasons, {
    bool? detailed,
  }) {
    return SessionSummaryRowsCompanion(
      sessionId: Value<String>(sessionId),
      detailed: detailed == null
          ? const Value<bool>.absent()
          : Value<bool>(detailed),
      bestLapMs: Value<int?>(brief.bestLapMs),
      lapCount: Value<int?>(brief.lapCount),
      totalTimeMs: Value<int?>(brief.totalTimeMs),
      topSpeedMph: Value<double?>(brief.topSpeedMph),
      scoreOverall: Value<double?>(brief.scoreOverall),
      scoreConfidence: Value<double?>(brief.scoreConfidence),
      scoreReasons: Value<String?>(encodeScoreReasons(reasons)),
    );
  }

  SessionSummaryRowsCompanion _summaryCompanion(
    String sessionId,
    ApiSessionSummary summary,
  ) {
    return SessionSummaryRowsCompanion.insert(
      id: Value<String?>(summary.id),
      sessionId: sessionId,
      detailed: const Value<bool>(true),
      bestLapMs: Value<int?>(summary.bestLapMs),
      avgLapMs: Value<int?>(summary.avgLapMs),
      lapCount: Value<int?>(summary.lapCount),
      totalTimeMs: Value<int?>(summary.totalTimeMs),
      topSpeedMph: Value<double?>(summary.topSpeedMph),
      topAccelG: Value<double?>(summary.topAccelG),
      totalDistanceM: Value<double?>(summary.totalDistanceM),
      durationMs: Value<int?>(summary.durationMs),
      avgSpeedMph: Value<double?>(summary.avgSpeedMph),
      maxLatG: Value<double?>(summary.maxLatG),
      maxLongG: Value<double?>(summary.maxLongG),
      peakG: Value<double?>(summary.peakG),
      scoreVersion: Value<int?>(summary.scoreVersion),
      scorePace: Value<double?>(summary.scorePace),
      scoreConsistency: Value<double?>(summary.scoreConsistency),
      scoreControl: Value<double?>(summary.scoreControl),
      scoreExecution: Value<double?>(summary.scoreExecution),
      controlGripScore: Value<double?>(summary.controlGripScore),
      controlSmoothScore: Value<double?>(summary.controlSmoothScore),
      scoreImprovement: Value<double?>(summary.scoreImprovement),
      scoreOverall: Value<double?>(summary.scoreOverall),
      scoreConfidence: Value<double?>(summary.scoreConfidence),
      scoreReasons: Value<String?>(encodeScoreReasons(summary.scoreReasons)),
      paceReferenceMs: Value<int?>(summary.paceReferenceMs),
      paceReferenceSource: Value<String?>(
        summary.paceReferenceSource?.apiValue,
      ),
      theoreticalBestMs: Value<int?>(summary.theoreticalBestMs),
      cleanLapCount: Value<int?>(summary.cleanLapCount),
      segmentCount: Value<int?>(summary.segmentCount),
      segmentSource: Value<String?>(summary.segmentSource?.apiValue),
      cornerCount: Value<int?>(summary.cornerCount),
      traceChannels: Value<String?>(
        summary.traceChannels == null
            ? null
            : jsonEncode(summary.traceChannels),
      ),
      computedAt: Value<DateTime?>(summary.computedAt),
    );
  }
}

/// Reads `score_reasons` back out of its cached JSON.
///
/// A blob that cannot be parsed reads as *no reasons recorded* rather than
/// throwing: a summary whose reasons are unreadable still shows every score it
/// has, and only the explanations beside the null ones go missing until the
/// next sync rewrites the row.
List<String>? _decodeStrings(String? stored) {
  if (stored == null) return null;
  final Object? decoded = jsonDecode(stored);
  return decoded is List<Object?>
      ? <String>[
          for (final Object? entry in decoded)
            if (entry is String) entry,
        ]
      : null;
}

ScoreReasons decodeScoreReasons(String? stored) {
  if (stored == null || stored.isEmpty) return const ScoreReasons.empty();
  try {
    return ScoreReasons.fromJson(jsonDecode(stored));
  } catch (error) {
    debugPrint('Orion: could not read a summary\'s score reasons: $error');
    return const ScoreReasons.empty();
  }
}

/// The other half of [decodeScoreReasons]. An empty map stores NULL rather
/// than `{}`, matching how Perseus values the column.
String? encodeScoreReasons(ScoreReasons reasons) =>
    reasons.isEmpty ? null : jsonEncode(reasons.toJson());
