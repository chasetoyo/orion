import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../api/models/api_session.dart';
import '../recorded_session.dart';
import '../recording_store.dart';
import 'app_database.dart';

/// [RecordingStore] backed by drift.
///
/// One of the files allowed to import `package:drift`.
class DriftRecordingStore implements RecordingStore {
  const DriftRecordingStore(this._db);

  final AppDatabase _db;

  @override
  Future<String> startRecording({
    required String id,
    required String? trackConfigId,
    required SessionType sessionType,
    required DateTime startedAt,
  }) async {
    await _db
        .into(_db.recordedSessionRows)
        .insert(
          RecordedSessionRowsCompanion.insert(
            id: id,
            trackConfigId: Value<String?>(trackConfigId),
            sessionType: Value<String>(sessionType.apiValue),
            startedAt: startedAt,
            uploadState: RecordingUploadState.recording.name,
            createdAt: DateTime.now().toUtc(),
          ),
        );
    return id;
  }

  @override
  Future<void> appendSamples(
    String recordingId,
    List<RecordedSample> samples,
  ) async {
    if (samples.isEmpty) return;

    await _db.batch((Batch batch) {
      batch.insertAll(_db.recordedSampleRows, <RecordedSampleRowsCompanion>[
        for (final RecordedSample sample in samples)
          RecordedSampleRowsCompanion.insert(
            recordingId: recordingId,
            lapNumber: sample.lapNumber,
            elapsedS: sample.elapsedS,
            lat: sample.lat,
            lng: sample.lng,
            accuracyM: Value<double>(sample.accuracyM),
            altitudeM: Value<double>(sample.altitudeM),
            speedMph: Value<double>(sample.speedMph),
            heading: Value<double>(sample.heading),
            accelX: Value<double>(sample.accelX),
            accelY: Value<double>(sample.accelY),
            accelZ: Value<double>(sample.accelZ),
            obd: Value<String?>(
              sample.obd == null ? null : jsonEncode(sample.obd),
            ),
            obdUpdate: Value<bool>(sample.obdUpdate),
            recordedAt: sample.recordedAt,
          ),
      ]);
    });
  }

  @override
  Future<void> openLap(
    String recordingId, {
    required int lapNumber,
    required DateTime startedAt,
  }) async {
    await _db
        .into(_db.recordedLapRows)
        .insert(
          RecordedLapRowsCompanion.insert(
            recordingId: recordingId,
            lapNumber: lapNumber,
            startedAt: startedAt,
          ),
          // The companion names only `startedAt`, so a conflict updates that
          // and leaves a close already written alone.
          onConflict: DoUpdate(
            (_) =>
                RecordedLapRowsCompanion(startedAt: Value<DateTime>(startedAt)),
          ),
        );
  }

  @override
  Future<void> closeLap(
    String recordingId, {
    required int lapNumber,
    required DateTime endedAt,
    required int durationMs,
  }) async {
    await (_db.update(_db.recordedLapRows)..where(
          ($RecordedLapRowsTable t) =>
              t.recordingId.equals(recordingId) & t.lapNumber.equals(lapNumber),
        ))
        .write(
          RecordedLapRowsCompanion(
            endedAt: Value<DateTime?>(endedAt),
            durationMs: Value<int?>(durationMs),
          ),
        );
  }

  @override
  Future<List<RecordedLap>> lapsFor(String recordingId) async {
    final List<RecordedLapRow> rows =
        await (_db.select(_db.recordedLapRows)
              ..where(
                ($RecordedLapRowsTable t) => t.recordingId.equals(recordingId),
              )
              ..orderBy(<OrderClauseGenerator<$RecordedLapRowsTable>>[
                ($RecordedLapRowsTable t) =>
                    OrderingTerm(expression: t.lapNumber),
              ]))
            .get();

    return <RecordedLap>[
      for (final RecordedLapRow row in rows)
        RecordedLap(
          lapNumber: row.lapNumber,
          startedAt: row.startedAt.toUtc(),
          endedAt: row.endedAt?.toUtc(),
          durationMs: row.durationMs,
        ),
    ];
  }

  @override
  Future<void> finishRecording(String recordingId, DateTime endedAt) async {
    await (_db.update(
      _db.recordedSessionRows,
    )..where(($RecordedSessionRowsTable t) => t.id.equals(recordingId))).write(
      RecordedSessionRowsCompanion(
        endedAt: Value<DateTime?>(endedAt),
        uploadState: Value<String>(RecordingUploadState.pending.name),
      ),
    );
  }

  @override
  Future<void> setSessionType(String recordingId, SessionType type) async {
    await (_db.update(
      _db.recordedSessionRows,
    )..where(($RecordedSessionRowsTable t) => t.id.equals(recordingId))).write(
      RecordedSessionRowsCompanion(sessionType: Value<String>(type.apiValue)),
    );
  }

  @override
  Future<void> setUploadState(
    String recordingId,
    RecordingUploadState state, {
    String? remoteSessionId,
    String? failureMessage,
  }) async {
    await (_db.update(
      _db.recordedSessionRows,
    )..where(($RecordedSessionRowsTable t) => t.id.equals(recordingId))).write(
      RecordedSessionRowsCompanion(
        uploadState: Value<String>(state.name),
        remoteSessionId: Value<String?>(remoteSessionId),
        // Always written, so a retry that succeeds clears the message a
        // previous failure left behind.
        failureMessage: Value<String?>(failureMessage),
      ),
    );
  }

  @override
  Stream<List<RecordedSession>> watchRecordings() {
    final SimpleSelectStatement<$RecordedSessionRowsTable, RecordedSessionRow>
    query = _db.select(_db.recordedSessionRows)
      ..orderBy(<OrderClauseGenerator<$RecordedSessionRowsTable>>[
        ($RecordedSessionRowsTable t) =>
            OrderingTerm(expression: t.startedAt, mode: OrderingMode.desc),
      ]);

    // Counts come from a second query per emission rather than a join: a
    // recording in progress gains rows continuously, and a joined aggregate
    // would re-emit the whole list on every flush.
    return query.watch().asyncMap((List<RecordedSessionRow> rows) async {
      return <RecordedSession>[
        for (final RecordedSessionRow row in rows) await _withCounts(row),
      ];
    });
  }

  @override
  Future<RecordedSession?> recordingById(String id) async {
    final RecordedSessionRow? row =
        await (_db.select(_db.recordedSessionRows)
              ..where(($RecordedSessionRowsTable t) => t.id.equals(id)))
            .getSingleOrNull();
    return row == null ? null : _withCounts(row);
  }

  @override
  Future<RecordedSession?> nextPendingUpload() async {
    final RecordedSessionRow? row =
        await (_db.select(_db.recordedSessionRows)
              ..where(
                ($RecordedSessionRowsTable t) =>
                    t.uploadState.equals(RecordingUploadState.pending.name),
              )
              ..orderBy(<OrderClauseGenerator<$RecordedSessionRowsTable>>[
                ($RecordedSessionRowsTable t) =>
                    OrderingTerm(expression: t.startedAt),
              ])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _withCounts(row);
  }

  @override
  Future<List<RecordedSample>> samplesFor(String recordingId) async {
    final List<RecordedSampleRow> rows =
        await (_db.select(_db.recordedSampleRows)
              ..where(
                ($RecordedSampleRowsTable t) =>
                    t.recordingId.equals(recordingId),
              )
              ..orderBy(<OrderClauseGenerator<$RecordedSampleRowsTable>>[
                ($RecordedSampleRowsTable t) =>
                    OrderingTerm(expression: t.recordedAt),
                // Fixes can share a millisecond after a clock adjustment;
                // the insert order breaks the tie so the result is stable.
                ($RecordedSampleRowsTable t) => OrderingTerm(expression: t.id),
              ]))
            .get();

    return <RecordedSample>[
      for (final RecordedSampleRow row in rows)
        RecordedSample(
          lapNumber: row.lapNumber,
          elapsedS: row.elapsedS,
          lat: row.lat,
          lng: row.lng,
          accuracyM: row.accuracyM,
          altitudeM: row.altitudeM,
          speedMph: row.speedMph,
          heading: row.heading,
          accelX: row.accelX,
          accelY: row.accelY,
          accelZ: row.accelZ,
          obd: _decodeObd(row.obd),
          obdUpdate: row.obdUpdate,
          recordedAt: row.recordedAt.toUtc(),
        ),
    ];
  }

  @override
  Future<void> deleteRecording(String recordingId) async {
    await _db.transaction(() async {
      await (_db.delete(_db.recordedSampleRows)..where(
            ($RecordedSampleRowsTable t) => t.recordingId.equals(recordingId),
          ))
          .go();
      await (_db.delete(_db.recordedLapRows)..where(
            ($RecordedLapRowsTable t) => t.recordingId.equals(recordingId),
          ))
          .go();
      await (_db.delete(
        _db.recordedSessionRows,
      )..where(($RecordedSessionRowsTable t) => t.id.equals(recordingId))).go();
    });
  }

  @override
  Future<List<RecordedSession>> interruptedRecordings() =>
      _inState(RecordingUploadState.recording);

  @override
  Future<List<RecordedSession>> stalledUploads() =>
      _inState(RecordingUploadState.uploading);

  Future<List<RecordedSession>> _inState(RecordingUploadState state) async {
    final List<RecordedSessionRow> rows =
        await (_db.select(_db.recordedSessionRows)..where(
              ($RecordedSessionRowsTable t) => t.uploadState.equals(state.name),
            ))
            .get();
    return <RecordedSession>[
      for (final RecordedSessionRow row in rows) await _withCounts(row),
    ];
  }

  /// Sample and completed-racing-lap counts for one recording.
  ///
  /// `lapNumber > 0` excludes the out-lap, matching how the backend counts
  /// laps — a card claiming four laps for three timed ones plus an out-lap
  /// would disagree with the session the server sends back.
  Future<RecordedSession> _withCounts(RecordedSessionRow row) async {
    final Expression<int> samples = _db.recordedSampleRows.id.count();
    final Expression<int> laps = _db.recordedSampleRows.lapNumber.count(
      distinct: true,
      filter: _db.recordedSampleRows.lapNumber.isBiggerThanValue(0),
    );

    final TypedResult result =
        await (_db.selectOnly(_db.recordedSampleRows)
              ..addColumns(<Expression<Object>>[samples, laps])
              ..where(_db.recordedSampleRows.recordingId.equals(row.id)))
            .getSingle();

    return RecordedSession(
      id: row.id,
      trackConfigId: row.trackConfigId,
      sessionType: SessionType.fromStored(row.sessionType),
      startedAt: row.startedAt.toUtc(),
      endedAt: row.endedAt?.toUtc(),
      uploadState: RecordingUploadState.fromName(row.uploadState),
      remoteSessionId: row.remoteSessionId,
      failureMessage: row.failureMessage,
      createdAt: row.createdAt.toUtc(),
      sampleCount: result.read(samples) ?? 0,
      lapCount: result.read(laps) ?? 0,
    );
  }

  /// Reads a stored OBD blob, tolerating anything that is not one.
  ///
  /// A row that cannot be parsed loses its engine channels and keeps its
  /// position, which is the right trade — the drive is the part that cannot be
  /// recovered from anywhere else.
  static Map<String, double>? _decodeObd(String? stored) {
    if (stored == null || stored.isEmpty) return null;
    try {
      final Object? parsed = jsonDecode(stored);
      if (parsed is! Map<String, Object?>) return null;
      return <String, double>{
        for (final MapEntry<String, Object?> entry in parsed.entries)
          if (entry.value is num) entry.key: (entry.value! as num).toDouble(),
      };
    } catch (error) {
      debugPrint('Orion: could not read a sample\'s OBD data: $error');
      return null;
    }
  }
}
