import 'dart:convert';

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
    await _db.transaction(() async {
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

      // A re-summarised session can have its laps re-judged, so the cached
      // classification goes with the stale summary. Samples are raw telemetry
      // and do not change.
      if (stale) {
        await (_db.delete(
          _db.lapRows,
        )..where(($LapRowsTable r) => r.sessionId.equals(session.id))).go();
      }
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
    return _db
        .into(_db.sessionSummaryRows)
        .insertOnConflictUpdate(_summaryCompanion(sessionId, summary));
  }

  @override
  Future<void> upsertLaps(String sessionId, List<ApiLap> laps) async {
    // Replace wholesale, same as track configs: laps have no tombstone, so
    // anything not in this payload no longer exists.
    await _db.transaction(() async {
      await (_db.delete(
        _db.lapRows,
      )..where(($LapRowsTable t) => t.sessionId.equals(sessionId))).go();
      await _db.batch((Batch batch) {
        batch.insertAll(
          _db.lapRows,
          laps.map(_lapCompanion),
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }

  @override
  Future<void> upsertSamples(
    String sessionId,
    int lapNumber,
    List<ApiTelemetrySample> samples,
  ) async {
    await _db.transaction(() async {
      await (_db.delete(_db.sampleRows)..where(
            ($SampleRowsTable t) =>
                t.sessionId.equals(sessionId) & t.lapNumber.equals(lapNumber),
          ))
          .go();
      await _db.batch((Batch batch) {
        batch.insertAll(
          _db.sampleRows,
          samples.map(_sampleCompanion),
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }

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
  Future<List<StoredLap>> lapsFor(String sessionId) async {
    final List<LapRow> rows =
        await (_db.select(_db.lapRows)
              ..where(($LapRowsTable t) => t.sessionId.equals(sessionId))
              ..orderBy(<OrderingTerm Function($LapRowsTable)>[
                ($LapRowsTable t) => OrderingTerm(expression: t.lapNumber),
              ]))
            .get();
    return rows.map(_toStoredLap).toList();
  }

  @override
  Future<List<StoredSample>> samplesFor(String sessionId, int lapNumber) async {
    final List<SampleRow> rows =
        await (_db.select(_db.sampleRows)
              ..where(
                ($SampleRowsTable t) =>
                    t.sessionId.equals(sessionId) &
                    t.lapNumber.equals(lapNumber),
              )
              ..orderBy(<OrderingTerm Function($SampleRowsTable)>[
                ($SampleRowsTable t) => OrderingTerm(expression: t.elapsedS),
              ]))
            .get();
    return rows.map(_toStoredSample).toList();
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
    // leave laps and samples orphaned against a session row that is gone.
    await _db.transaction(() => _deleteRows(id));
  }

  Future<void> _deleteRows(String id) async {
    await (_db.delete(
      _db.sampleRows,
    )..where(($SampleRowsTable r) => r.sessionId.equals(id))).go();
    await (_db.delete(
      _db.lapRows,
    )..where(($LapRowsTable r) => r.sessionId.equals(id))).go();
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
      await _db.delete(_db.sampleRows).go();
      await _db.delete(_db.lapRows).go();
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

  StoredLap _toStoredLap(LapRow row) => StoredLap(
    id: row.id,
    sessionId: row.sessionId,
    lapNumber: row.lapNumber,
    quality: LapQuality.fromApi(row.quality),
    qualityReason: row.qualityReason,
    startedAt: row.startedAt?.toUtc(),
    endedAt: row.endedAt?.toUtc(),
    durationMs: row.durationMs,
    createdAt: row.createdAt?.toUtc(),
  );

  StoredSample _toStoredSample(SampleRow row) => StoredSample(
    id: row.id,
    sessionId: row.sessionId,
    lapId: row.lapId,
    lapNumber: row.lapNumber,
    elapsedS: row.elapsedS,
    gpsUpdate: row.gpsUpdate,
    gpsDelaySeconds: row.gpsDelaySeconds,
    accuracyM: row.accuracyM,
    lat: row.lat,
    lng: row.lng,
    altitudeM: row.altitudeM,
    speedMph: row.speedMph,
    heading: row.heading,
    accelX: row.accelX,
    accelY: row.accelY,
    accelZ: row.accelZ,
    obdUpdate: row.obdUpdate,
    obd: decodeSampleObd(row.obd),
    recordedAt: row.recordedAt?.toUtc(),
  );

  SessionRowsCompanion _sessionCompanion(ApiSession session) {
    return SessionRowsCompanion.insert(
      id: session.id,
      userId: session.userId,
      trackConfigId: Value<String?>(session.trackConfigId),
      status: Value<String?>(session.status?.apiValue),
      sessionType: Value<String?>(session.sessionType?.apiValue),
      isPersonalBest: Value<bool>(session.isPersonalBest),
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

  LapRowsCompanion _lapCompanion(ApiLap lap) {
    return LapRowsCompanion.insert(
      id: lap.id,
      sessionId: lap.sessionId,
      lapNumber: lap.lapNumber,
      quality: Value<String?>(lap.quality.apiValue),
      qualityReason: Value<String?>(lap.qualityReason),
      startedAt: Value<DateTime?>(lap.startedAt),
      endedAt: Value<DateTime?>(lap.endedAt),
      durationMs: Value<int?>(lap.durationMs),
      createdAt: Value<DateTime?>(lap.createdAt),
    );
  }

  SampleRowsCompanion _sampleCompanion(ApiTelemetrySample sample) {
    return SampleRowsCompanion.insert(
      id: sample.id,
      sessionId: sample.sessionId,
      lapId: Value<String?>(sample.lapId),
      lapNumber: Value<int?>(sample.lapNumber),
      elapsedS: sample.elapsedS,
      gpsUpdate: Value<bool>(sample.gpsUpdate),
      gpsDelaySeconds: Value<double>(sample.gpsDelaySeconds),
      accuracyM: Value<double>(sample.accuracyM),
      lat: sample.lat,
      lng: sample.lng,
      altitudeM: Value<double>(sample.altitudeM),
      speedMph: Value<double>(sample.speedMph),
      heading: Value<double>(sample.heading),
      accelX: Value<double>(sample.accelX),
      accelY: Value<double>(sample.accelY),
      accelZ: Value<double>(sample.accelZ),
      obdUpdate: Value<bool>(sample.obdUpdate),
      // The wire model already parses this; it used to be dropped here, which
      // is why playback had no engine data to show.
      obd: Value<String?>(sample.obd.isEmpty ? null : jsonEncode(sample.obd)),
      recordedAt: Value<DateTime?>(sample.recordedAt),
    );
  }
}

/// Reads a stored OBD blob, tolerating anything that is not one.
///
/// A row that cannot be parsed loses its engine channels and keeps its
/// position — the trace is the part worth protecting, and this table is a
/// cache that a re-sync will rebuild anyway.
Map<String, double>? decodeSampleObd(String? stored) {
  if (stored == null || stored.isEmpty) return null;
  try {
    final Object? parsed = jsonDecode(stored);
    if (parsed is! Map<String, Object?>) return null;
    return <String, double>{
      for (final MapEntry<String, Object?> entry in parsed.entries)
        if (entry.value is num) entry.key: (entry.value! as num).toDouble(),
    };
  } catch (error) {
    debugPrint('Orion: could not read a synced sample\'s OBD data: $error');
    return null;
  }
}

/// Reads `score_reasons` back out of its cached JSON.
///
/// A blob that cannot be parsed reads as *no reasons recorded* rather than
/// throwing — same rule as [decodeSampleObd], and with a sharper consequence
/// here: a summary whose reasons are unreadable still shows every score it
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
