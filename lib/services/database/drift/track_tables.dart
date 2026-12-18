import 'package:drift/drift.dart';

/// The synced track catalog.
///
/// A cache of a server-owned table, not user data — it can be dropped and
/// refetched at any time, which is why `onUpgrade` is allowed to recreate it.
@DataClassName('TrackRow')
class TrackRows extends Table {
  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get country => text().nullable()();

  /// The primary type, as its API string. Stored denormalised rather than as
  /// an enum index so a type added server-side round-trips through an older
  /// build untouched.
  TextColumn get trackType => text().nullable()();

  /// Every type this venue supports, comma-separated. A join table would be
  /// three queries and a migration to filter on something that is never more
  /// than three short strings.
  TextColumn get types => text().withDefault(const Constant(''))();

  IntColumn get lengthM => integer().nullable()();

  RealColumn get centerLat => real().nullable()();

  RealColumn get centerLng => real().nullable()();

  BoolColumn get official => boolean().withDefault(const Constant(false))();

  /// The server's `updated_at`. Drives incremental sync — the newest value
  /// here becomes the next request's `updated_after`.
  DateTimeColumn get updatedAt => dateTime().nullable()();

  /// Owning user, for a private track. Null for every official track. The
  /// server only ever sends a caller their own private tracks (it scopes the
  /// list query to `official = true OR user_id = caller`), so a non-null
  /// value here is guaranteed to be the signed-in user's — see
  /// `StoredTrack.isMine`.
  TextColumn get userId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Configurations, one row per layout.
@DataClassName('TrackConfigRow')
class TrackConfigRows extends Table {
  TextColumn get id => text()();

  TextColumn get trackId => text().references(TrackRows, #id)();

  TextColumn get name => text()();

  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();

  BoolColumn get official => boolean().withDefault(const Constant(false))();

  /// Who made this layout. Null for every seeded one. The server only ever
  /// sends this device configs it may see (its list filters to
  /// `official = true OR created_by = caller`), so a non-null value here means
  /// the layout is this driver's — which is what gates editing and deleting it.
  TextColumn get createdBy => text().nullable()();

  /// Whether any session has been timed on this layout — see
  /// `StoredTrackConfig.isLocked`.
  BoolColumn get hasSessions => boolean().withDefault(const Constant(false))();

  RealColumn get lengthM => real().nullable()();

  /// `cw`, `ccw` or null. Derived server-side from corner order.
  TextColumn get direction => text().nullable()();

  // Geometry is kept as the JSON text exactly as received and parsed only when
  // a layout is actually drawn. Modelling Bézier paths in SQLite would buy
  // nothing: nothing queries them, and sync would pay to decode hundreds of
  // paths nobody has looked at.
  TextColumn get startLine => text().nullable()();

  TextColumn get finishLine => text().nullable()();

  TextColumn get splitLines => text().nullable()();

  TextColumn get corners => text().nullable()();

  TextColumn get sampleDrivingLine => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
