import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../api/models/api_track.dart';
import '../stored_track.dart';
import '../track_store.dart';
import 'app_database.dart';

/// [TrackStore] backed by drift.
///
/// One of only three files allowed to import `package:drift`. Everything
/// drift-shaped — companions, joins, row classes — is converted here into the
/// app's own [StoredTrack].
class DriftTrackStore implements TrackStore {
  const DriftTrackStore(this._db);

  final AppDatabase _db;

  @override
  Future<void> upsertTracks(List<ApiTrackWithConfigs> tracks) async {
    if (tracks.isEmpty) return;

    await _db.transaction(() async {
      for (final ApiTrackWithConfigs entry in tracks) {
        await _db
            .into(_db.trackRows)
            .insertOnConflictUpdate(_trackCompanion(entry.track));

        // Replace rather than merge: a layout removed upstream sends no
        // tombstone, so anything not in this payload no longer exists.
        await (_db.delete(_db.trackConfigRows)..where(
              ($TrackConfigRowsTable t) => t.trackId.equals(entry.track.id),
            ))
            .go();

        await _db.batch((Batch batch) {
          batch.insertAll(
            _db.trackConfigRows,
            entry.configs.map(_configCompanion),
            mode: InsertMode.insertOrReplace,
          );
        });
      }
    });
  }

  @override
  Future<void> replaceAll(List<ApiTrackWithConfigs> tracks) async {
    // One transaction, so readers never observe a half-empty catalog.
    await _db.transaction(() async {
      await _db.delete(_db.trackConfigRows).go();
      await _db.delete(_db.trackRows).go();

      // insertOrReplace rather than a plain insert: offset pagination can hand
      // back the same row twice when the server-side ordering shifts between
      // pages, and a duplicate must not abort the whole sync.
      await _db.batch((Batch batch) {
        batch
          ..insertAll(
            _db.trackRows,
            tracks.map((ApiTrackWithConfigs e) => _trackCompanion(e.track)),
            mode: InsertMode.insertOrReplace,
          )
          ..insertAll(
            _db.trackConfigRows,
            tracks.expand(
              (ApiTrackWithConfigs e) => e.configs.map(_configCompanion),
            ),
            mode: InsertMode.insertOrReplace,
          );
      });
    });
  }

  @override
  Stream<List<StoredTrack>> watchTracks() =>
      _catalogQuery().watch().map(_assembleJoined);

  @override
  Future<List<StoredTrack>> allTracks() async =>
      _assembleJoined(await _catalogQuery().get());

  /// One left-outer join rather than two queries.
  ///
  /// Watching two tables separately meant an `asyncMap` issuing a second query
  /// while a write transaction was still open, which drift serialises — so the
  /// stream deadlocked against the very write that triggered it. A single
  /// query has one dependency set and no such window. The duplicated track
  /// columns across config rows are irrelevant at a few hundred tracks.
  JoinedSelectStatement<HasResultSet, dynamic> _catalogQuery() {
    return _db.select(_db.trackRows).join(<Join<HasResultSet, dynamic>>[
      leftOuterJoin(
        _db.trackConfigRows,
        _db.trackConfigRows.trackId.equalsExp(_db.trackRows.id),
      ),
    ]);
  }

  @override
  Future<StoredTrack?> trackById(String id) async {
    final List<StoredTrack> tracks = _assembleJoined(
      await (_catalogQuery()..where(_db.trackRows.id.equals(id))).get(),
    );
    return tracks.isEmpty ? null : tracks.first;
  }

  @override
  Future<int> count() async {
    final Expression<int> total = _db.trackRows.id.count();
    final TypedResult row = await (_db.selectOnly(
      _db.trackRows,
    )..addColumns(<Expression<Object>>[total])).getSingle();
    return row.read(total) ?? 0;
  }

  @override
  Future<Set<String>> trackIds() async {
    final List<TypedResult> rows = await (_db.selectOnly(
      _db.trackRows,
    )..addColumns(<Expression<Object>>[_db.trackRows.id])).get();
    return <String>{
      for (final TypedResult row in rows) row.read(_db.trackRows.id)!,
    };
  }

  @override
  Future<DateTime?> latestUpdatedAt() async {
    final Expression<DateTime> newest = _db.trackRows.updatedAt.max();
    final TypedResult row = await (_db.selectOnly(
      _db.trackRows,
    )..addColumns(<Expression<Object>>[newest])).getSingle();
    // SQLite has no timezone; drift hands back local time. The watermark goes
    // straight into an `updated_after` query param, so normalise it here.
    return row.read(newest)?.toUtc();
  }

  @override
  Future<void> clearPrivate() async {
    await _db.transaction(() async {
      final JoinedSelectStatement<HasResultSet, dynamic> privateTracks =
          _db.selectOnly(_db.trackRows)
            ..addColumns(<Expression<Object>>[_db.trackRows.id])
            ..where(_db.trackRows.official.equals(false));
      await (_db.delete(_db.trackConfigRows)..where(
            ($TrackConfigRowsTable t) =>
                t.official.equals(false) | t.trackId.isInQuery(privateTracks),
          ))
          .go();
      await (_db.delete(
        _db.trackRows,
      )..where(($TrackRowsTable t) => t.official.equals(false))).go();
    });
  }

  @override
  Future<void> deleteTrack(String id) => deleteTracks(<String>{id});

  @override
  Future<void> deleteTracks(Set<String> ids) async {
    // Configurations first: TrackConfigRows.trackId references TrackRows.id,
    // so a leftover child row would violate that reference.
    // One id per statement, because SQLite limits how many one can carry.
    await _db.transaction(() async {
      for (final String id in ids) {
        await (_db.delete(
          _db.trackConfigRows,
        )..where(($TrackConfigRowsTable t) => t.trackId.equals(id))).go();
        await (_db.delete(
          _db.trackRows,
        )..where(($TrackRowsTable t) => t.id.equals(id))).go();
      }
    });
  }

  @override
  Future<void> deleteConfig(String configId) async {
    await (_db.delete(
      _db.trackConfigRows,
    )..where(($TrackConfigRowsTable t) => t.id.equals(configId))).go();
  }

  /// Collapses the joined rows back into one [StoredTrack] per track.
  List<StoredTrack> _assembleJoined(List<TypedResult> results) {
    final Map<String, TrackRow> tracks = <String, TrackRow>{};
    final Map<String, List<TrackConfigRow>> byTrack =
        <String, List<TrackConfigRow>>{};

    for (final TypedResult result in results) {
      final TrackRow track = result.readTable(_db.trackRows);
      tracks[track.id] = track;

      // Null for a track that has no configurations — the outer join's point.
      final TrackConfigRow? config = result.readTableOrNull(
        _db.trackConfigRows,
      );
      if (config != null) {
        byTrack
            .putIfAbsent(config.trackId, () => <TrackConfigRow>[])
            .add(config);
      }
    }

    return <StoredTrack>[
      for (final TrackRow row in tracks.values)
        StoredTrack(
          id: row.id,
          name: row.name,
          official: row.official,
          country: row.country,
          trackType: TrackType.fromApi(row.trackType),
          types: <TrackType>[
            for (final String value in row.types.split(','))
              if (TrackType.fromApi(value) case final TrackType type) type,
          ],
          length: row.lengthM == null
              ? null
              : Distance.fromMetres(row.lengthM!.toDouble()),
          center: row.centerLat == null || row.centerLng == null
              ? null
              : GeoPoint(latitude: row.centerLat!, longitude: row.centerLng!),
          updatedAt: row.updatedAt?.toUtc(),
          userId: row.userId,
          configs: <StoredTrackConfig>[
            for (final TrackConfigRow config
                in byTrack[row.id] ?? const <TrackConfigRow>[])
              StoredTrackConfig(
                id: config.id,
                trackId: config.trackId,
                name: config.name,
                isDefault: config.isDefault,
                official: config.official,
                createdBy: config.createdBy,
                hasSessions: config.hasSessions,
                length: config.lengthM == null
                    ? null
                    : Distance.fromMetres(config.lengthM!),
                direction: TrackDirection.fromApi(config.direction),
                startLine: config.startLine,
                finishLine: config.finishLine,
                splitLines: config.splitLines,
                corners: config.corners,
                sampleDrivingLine: config.sampleDrivingLine,
              ),
          ],
        ),
    ];
  }

  TrackRowsCompanion _trackCompanion(ApiTrack track) {
    return TrackRowsCompanion.insert(
      id: track.id,
      name: track.name,
      country: Value<String?>(track.country),
      trackType: Value<String?>(track.trackType?.apiValue),
      types: Value<String>(
        track.types.map((TrackType t) => t.apiValue).join(','),
      ),
      lengthM: Value<int?>(track.lengthM),
      centerLat: Value<double?>(track.center?.latitude),
      centerLng: Value<double?>(track.center?.longitude),
      official: Value<bool>(track.official),
      updatedAt: Value<DateTime?>(track.updatedAt),
      userId: Value<String?>(track.userId),
    );
  }

  TrackConfigRowsCompanion _configCompanion(ApiTrackConfig config) {
    return TrackConfigRowsCompanion.insert(
      id: config.id,
      trackId: config.trackId,
      name: config.name,
      isDefault: Value<bool>(config.isDefault),
      official: Value<bool>(config.official),
      createdBy: Value<String?>(config.createdBy),
      hasSessions: Value<bool>(config.hasSessions),
      lengthM: Value<double?>(config.lengthM),
      direction: Value<String?>(config.direction?.apiValue),
      startLine: Value<String?>(_encode(config.startLine)),
      finishLine: Value<String?>(_encode(config.finishLine)),
      splitLines: Value<String?>(_encode(config.splitLines)),
      corners: Value<String?>(_encode(config.corners)),
      sampleDrivingLine: Value<String?>(_encode(config.sampleDrivingLine)),
    );
  }

  /// Geometry is stored as text. It arrives decoded from the HTTP layer, so it
  /// is re-encoded once here rather than being parsed on every draw.
  String? _encode(Object? value) {
    if (value == null) return null;
    if (value is String) return value.isEmpty ? null : value;
    try {
      return jsonEncode(value);
    } on JsonUnsupportedObjectError {
      return null;
    }
  }
}
