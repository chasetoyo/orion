// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $TrackRowsTable extends TrackRows
    with TableInfo<$TrackRowsTable, TrackRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countryMeta = const VerificationMeta(
    'country',
  );
  @override
  late final GeneratedColumn<String> country = GeneratedColumn<String>(
    'country',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackTypeMeta = const VerificationMeta(
    'trackType',
  );
  @override
  late final GeneratedColumn<String> trackType = GeneratedColumn<String>(
    'track_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typesMeta = const VerificationMeta('types');
  @override
  late final GeneratedColumn<String> types = GeneratedColumn<String>(
    'types',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _lengthMMeta = const VerificationMeta(
    'lengthM',
  );
  @override
  late final GeneratedColumn<int> lengthM = GeneratedColumn<int>(
    'length_m',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _centerLatMeta = const VerificationMeta(
    'centerLat',
  );
  @override
  late final GeneratedColumn<double> centerLat = GeneratedColumn<double>(
    'center_lat',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _centerLngMeta = const VerificationMeta(
    'centerLng',
  );
  @override
  late final GeneratedColumn<double> centerLng = GeneratedColumn<double>(
    'center_lng',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _officialMeta = const VerificationMeta(
    'official',
  );
  @override
  late final GeneratedColumn<bool> official = GeneratedColumn<bool>(
    'official',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("official" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    country,
    trackType,
    types,
    lengthM,
    centerLat,
    centerLng,
    official,
    updatedAt,
    userId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('country')) {
      context.handle(
        _countryMeta,
        country.isAcceptableOrUnknown(data['country']!, _countryMeta),
      );
    }
    if (data.containsKey('track_type')) {
      context.handle(
        _trackTypeMeta,
        trackType.isAcceptableOrUnknown(data['track_type']!, _trackTypeMeta),
      );
    }
    if (data.containsKey('types')) {
      context.handle(
        _typesMeta,
        types.isAcceptableOrUnknown(data['types']!, _typesMeta),
      );
    }
    if (data.containsKey('length_m')) {
      context.handle(
        _lengthMMeta,
        lengthM.isAcceptableOrUnknown(data['length_m']!, _lengthMMeta),
      );
    }
    if (data.containsKey('center_lat')) {
      context.handle(
        _centerLatMeta,
        centerLat.isAcceptableOrUnknown(data['center_lat']!, _centerLatMeta),
      );
    }
    if (data.containsKey('center_lng')) {
      context.handle(
        _centerLngMeta,
        centerLng.isAcceptableOrUnknown(data['center_lng']!, _centerLngMeta),
      );
    }
    if (data.containsKey('official')) {
      context.handle(
        _officialMeta,
        official.isAcceptableOrUnknown(data['official']!, _officialMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TrackRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      country: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}country'],
      ),
      trackType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_type'],
      ),
      types: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}types'],
      )!,
      lengthM: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}length_m'],
      ),
      centerLat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}center_lat'],
      ),
      centerLng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}center_lng'],
      ),
      official: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}official'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      ),
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      ),
    );
  }

  @override
  $TrackRowsTable createAlias(String alias) {
    return $TrackRowsTable(attachedDatabase, alias);
  }
}

class TrackRow extends DataClass implements Insertable<TrackRow> {
  final String id;
  final String name;
  final String? country;

  /// The primary type, as its API string. Stored denormalised rather than as
  /// an enum index so a type added server-side round-trips through an older
  /// build untouched.
  final String? trackType;

  /// Every type this venue supports, comma-separated. A join table would be
  /// three queries and a migration to filter on something that is never more
  /// than three short strings.
  final String types;
  final int? lengthM;
  final double? centerLat;
  final double? centerLng;
  final bool official;

  /// The server's `updated_at`. Drives incremental sync — the newest value
  /// here becomes the next request's `updated_after`.
  final DateTime? updatedAt;

  /// Owning user, for a private track. Null for every official track. The
  /// server only ever sends a caller their own private tracks (it scopes the
  /// list query to `official = true OR user_id = caller`), so a non-null
  /// value here is guaranteed to be the signed-in user's — see
  /// `StoredTrack.isMine`.
  final String? userId;
  const TrackRow({
    required this.id,
    required this.name,
    this.country,
    this.trackType,
    required this.types,
    this.lengthM,
    this.centerLat,
    this.centerLng,
    required this.official,
    this.updatedAt,
    this.userId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || country != null) {
      map['country'] = Variable<String>(country);
    }
    if (!nullToAbsent || trackType != null) {
      map['track_type'] = Variable<String>(trackType);
    }
    map['types'] = Variable<String>(types);
    if (!nullToAbsent || lengthM != null) {
      map['length_m'] = Variable<int>(lengthM);
    }
    if (!nullToAbsent || centerLat != null) {
      map['center_lat'] = Variable<double>(centerLat);
    }
    if (!nullToAbsent || centerLng != null) {
      map['center_lng'] = Variable<double>(centerLng);
    }
    map['official'] = Variable<bool>(official);
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<DateTime>(updatedAt);
    }
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<String>(userId);
    }
    return map;
  }

  TrackRowsCompanion toCompanion(bool nullToAbsent) {
    return TrackRowsCompanion(
      id: Value(id),
      name: Value(name),
      country: country == null && nullToAbsent
          ? const Value.absent()
          : Value(country),
      trackType: trackType == null && nullToAbsent
          ? const Value.absent()
          : Value(trackType),
      types: Value(types),
      lengthM: lengthM == null && nullToAbsent
          ? const Value.absent()
          : Value(lengthM),
      centerLat: centerLat == null && nullToAbsent
          ? const Value.absent()
          : Value(centerLat),
      centerLng: centerLng == null && nullToAbsent
          ? const Value.absent()
          : Value(centerLng),
      official: Value(official),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      userId: userId == null && nullToAbsent
          ? const Value.absent()
          : Value(userId),
    );
  }

  factory TrackRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      country: serializer.fromJson<String?>(json['country']),
      trackType: serializer.fromJson<String?>(json['trackType']),
      types: serializer.fromJson<String>(json['types']),
      lengthM: serializer.fromJson<int?>(json['lengthM']),
      centerLat: serializer.fromJson<double?>(json['centerLat']),
      centerLng: serializer.fromJson<double?>(json['centerLng']),
      official: serializer.fromJson<bool>(json['official']),
      updatedAt: serializer.fromJson<DateTime?>(json['updatedAt']),
      userId: serializer.fromJson<String?>(json['userId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'country': serializer.toJson<String?>(country),
      'trackType': serializer.toJson<String?>(trackType),
      'types': serializer.toJson<String>(types),
      'lengthM': serializer.toJson<int?>(lengthM),
      'centerLat': serializer.toJson<double?>(centerLat),
      'centerLng': serializer.toJson<double?>(centerLng),
      'official': serializer.toJson<bool>(official),
      'updatedAt': serializer.toJson<DateTime?>(updatedAt),
      'userId': serializer.toJson<String?>(userId),
    };
  }

  TrackRow copyWith({
    String? id,
    String? name,
    Value<String?> country = const Value.absent(),
    Value<String?> trackType = const Value.absent(),
    String? types,
    Value<int?> lengthM = const Value.absent(),
    Value<double?> centerLat = const Value.absent(),
    Value<double?> centerLng = const Value.absent(),
    bool? official,
    Value<DateTime?> updatedAt = const Value.absent(),
    Value<String?> userId = const Value.absent(),
  }) => TrackRow(
    id: id ?? this.id,
    name: name ?? this.name,
    country: country.present ? country.value : this.country,
    trackType: trackType.present ? trackType.value : this.trackType,
    types: types ?? this.types,
    lengthM: lengthM.present ? lengthM.value : this.lengthM,
    centerLat: centerLat.present ? centerLat.value : this.centerLat,
    centerLng: centerLng.present ? centerLng.value : this.centerLng,
    official: official ?? this.official,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    userId: userId.present ? userId.value : this.userId,
  );
  TrackRow copyWithCompanion(TrackRowsCompanion data) {
    return TrackRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      country: data.country.present ? data.country.value : this.country,
      trackType: data.trackType.present ? data.trackType.value : this.trackType,
      types: data.types.present ? data.types.value : this.types,
      lengthM: data.lengthM.present ? data.lengthM.value : this.lengthM,
      centerLat: data.centerLat.present ? data.centerLat.value : this.centerLat,
      centerLng: data.centerLng.present ? data.centerLng.value : this.centerLng,
      official: data.official.present ? data.official.value : this.official,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      userId: data.userId.present ? data.userId.value : this.userId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('country: $country, ')
          ..write('trackType: $trackType, ')
          ..write('types: $types, ')
          ..write('lengthM: $lengthM, ')
          ..write('centerLat: $centerLat, ')
          ..write('centerLng: $centerLng, ')
          ..write('official: $official, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('userId: $userId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    country,
    trackType,
    types,
    lengthM,
    centerLat,
    centerLng,
    official,
    updatedAt,
    userId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.country == this.country &&
          other.trackType == this.trackType &&
          other.types == this.types &&
          other.lengthM == this.lengthM &&
          other.centerLat == this.centerLat &&
          other.centerLng == this.centerLng &&
          other.official == this.official &&
          other.updatedAt == this.updatedAt &&
          other.userId == this.userId);
}

class TrackRowsCompanion extends UpdateCompanion<TrackRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> country;
  final Value<String?> trackType;
  final Value<String> types;
  final Value<int?> lengthM;
  final Value<double?> centerLat;
  final Value<double?> centerLng;
  final Value<bool> official;
  final Value<DateTime?> updatedAt;
  final Value<String?> userId;
  final Value<int> rowid;
  const TrackRowsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.country = const Value.absent(),
    this.trackType = const Value.absent(),
    this.types = const Value.absent(),
    this.lengthM = const Value.absent(),
    this.centerLat = const Value.absent(),
    this.centerLng = const Value.absent(),
    this.official = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.userId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackRowsCompanion.insert({
    required String id,
    required String name,
    this.country = const Value.absent(),
    this.trackType = const Value.absent(),
    this.types = const Value.absent(),
    this.lengthM = const Value.absent(),
    this.centerLat = const Value.absent(),
    this.centerLng = const Value.absent(),
    this.official = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.userId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<TrackRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? country,
    Expression<String>? trackType,
    Expression<String>? types,
    Expression<int>? lengthM,
    Expression<double>? centerLat,
    Expression<double>? centerLng,
    Expression<bool>? official,
    Expression<DateTime>? updatedAt,
    Expression<String>? userId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (country != null) 'country': country,
      if (trackType != null) 'track_type': trackType,
      if (types != null) 'types': types,
      if (lengthM != null) 'length_m': lengthM,
      if (centerLat != null) 'center_lat': centerLat,
      if (centerLng != null) 'center_lng': centerLng,
      if (official != null) 'official': official,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (userId != null) 'user_id': userId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackRowsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? country,
    Value<String?>? trackType,
    Value<String>? types,
    Value<int?>? lengthM,
    Value<double?>? centerLat,
    Value<double?>? centerLng,
    Value<bool>? official,
    Value<DateTime?>? updatedAt,
    Value<String?>? userId,
    Value<int>? rowid,
  }) {
    return TrackRowsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      country: country ?? this.country,
      trackType: trackType ?? this.trackType,
      types: types ?? this.types,
      lengthM: lengthM ?? this.lengthM,
      centerLat: centerLat ?? this.centerLat,
      centerLng: centerLng ?? this.centerLng,
      official: official ?? this.official,
      updatedAt: updatedAt ?? this.updatedAt,
      userId: userId ?? this.userId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (country.present) {
      map['country'] = Variable<String>(country.value);
    }
    if (trackType.present) {
      map['track_type'] = Variable<String>(trackType.value);
    }
    if (types.present) {
      map['types'] = Variable<String>(types.value);
    }
    if (lengthM.present) {
      map['length_m'] = Variable<int>(lengthM.value);
    }
    if (centerLat.present) {
      map['center_lat'] = Variable<double>(centerLat.value);
    }
    if (centerLng.present) {
      map['center_lng'] = Variable<double>(centerLng.value);
    }
    if (official.present) {
      map['official'] = Variable<bool>(official.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackRowsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('country: $country, ')
          ..write('trackType: $trackType, ')
          ..write('types: $types, ')
          ..write('lengthM: $lengthM, ')
          ..write('centerLat: $centerLat, ')
          ..write('centerLng: $centerLng, ')
          ..write('official: $official, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('userId: $userId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TrackConfigRowsTable extends TrackConfigRows
    with TableInfo<$TrackConfigRowsTable, TrackConfigRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackConfigRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES track_rows (id)',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta(
    'isDefault',
  );
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _officialMeta = const VerificationMeta(
    'official',
  );
  @override
  late final GeneratedColumn<bool> official = GeneratedColumn<bool>(
    'official',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("official" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hasSessionsMeta = const VerificationMeta(
    'hasSessions',
  );
  @override
  late final GeneratedColumn<bool> hasSessions = GeneratedColumn<bool>(
    'has_sessions',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("has_sessions" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lengthMMeta = const VerificationMeta(
    'lengthM',
  );
  @override
  late final GeneratedColumn<double> lengthM = GeneratedColumn<double>(
    'length_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startLineMeta = const VerificationMeta(
    'startLine',
  );
  @override
  late final GeneratedColumn<String> startLine = GeneratedColumn<String>(
    'start_line',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _finishLineMeta = const VerificationMeta(
    'finishLine',
  );
  @override
  late final GeneratedColumn<String> finishLine = GeneratedColumn<String>(
    'finish_line',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _splitLinesMeta = const VerificationMeta(
    'splitLines',
  );
  @override
  late final GeneratedColumn<String> splitLines = GeneratedColumn<String>(
    'split_lines',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cornersMeta = const VerificationMeta(
    'corners',
  );
  @override
  late final GeneratedColumn<String> corners = GeneratedColumn<String>(
    'corners',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sampleDrivingLineMeta = const VerificationMeta(
    'sampleDrivingLine',
  );
  @override
  late final GeneratedColumn<String> sampleDrivingLine =
      GeneratedColumn<String>(
        'sample_driving_line',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    name,
    isDefault,
    official,
    createdBy,
    hasSessions,
    lengthM,
    direction,
    startLine,
    finishLine,
    splitLines,
    corners,
    sampleDrivingLine,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_config_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackConfigRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('is_default')) {
      context.handle(
        _isDefaultMeta,
        isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta),
      );
    }
    if (data.containsKey('official')) {
      context.handle(
        _officialMeta,
        official.isAcceptableOrUnknown(data['official']!, _officialMeta),
      );
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    }
    if (data.containsKey('has_sessions')) {
      context.handle(
        _hasSessionsMeta,
        hasSessions.isAcceptableOrUnknown(
          data['has_sessions']!,
          _hasSessionsMeta,
        ),
      );
    }
    if (data.containsKey('length_m')) {
      context.handle(
        _lengthMMeta,
        lengthM.isAcceptableOrUnknown(data['length_m']!, _lengthMMeta),
      );
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    }
    if (data.containsKey('start_line')) {
      context.handle(
        _startLineMeta,
        startLine.isAcceptableOrUnknown(data['start_line']!, _startLineMeta),
      );
    }
    if (data.containsKey('finish_line')) {
      context.handle(
        _finishLineMeta,
        finishLine.isAcceptableOrUnknown(data['finish_line']!, _finishLineMeta),
      );
    }
    if (data.containsKey('split_lines')) {
      context.handle(
        _splitLinesMeta,
        splitLines.isAcceptableOrUnknown(data['split_lines']!, _splitLinesMeta),
      );
    }
    if (data.containsKey('corners')) {
      context.handle(
        _cornersMeta,
        corners.isAcceptableOrUnknown(data['corners']!, _cornersMeta),
      );
    }
    if (data.containsKey('sample_driving_line')) {
      context.handle(
        _sampleDrivingLineMeta,
        sampleDrivingLine.isAcceptableOrUnknown(
          data['sample_driving_line']!,
          _sampleDrivingLineMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TrackConfigRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackConfigRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      isDefault: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default'],
      )!,
      official: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}official'],
      )!,
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      ),
      hasSessions: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}has_sessions'],
      )!,
      lengthM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}length_m'],
      ),
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      ),
      startLine: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_line'],
      ),
      finishLine: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}finish_line'],
      ),
      splitLines: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}split_lines'],
      ),
      corners: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}corners'],
      ),
      sampleDrivingLine: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sample_driving_line'],
      ),
    );
  }

  @override
  $TrackConfigRowsTable createAlias(String alias) {
    return $TrackConfigRowsTable(attachedDatabase, alias);
  }
}

class TrackConfigRow extends DataClass implements Insertable<TrackConfigRow> {
  final String id;
  final String trackId;
  final String name;
  final bool isDefault;
  final bool official;

  /// Who made this layout. Null for every seeded one. The server only ever
  /// sends this device configs it may see (its list filters to
  /// `official = true OR created_by = caller`), so a non-null value here means
  /// the layout is this driver's — which is what gates editing and deleting it.
  final String? createdBy;

  /// Whether any session has been timed on this layout — see
  /// `StoredTrackConfig.isLocked`.
  final bool hasSessions;
  final double? lengthM;

  /// `cw`, `ccw` or null. Derived server-side from corner order.
  final String? direction;
  final String? startLine;
  final String? finishLine;
  final String? splitLines;
  final String? corners;
  final String? sampleDrivingLine;
  const TrackConfigRow({
    required this.id,
    required this.trackId,
    required this.name,
    required this.isDefault,
    required this.official,
    this.createdBy,
    required this.hasSessions,
    this.lengthM,
    this.direction,
    this.startLine,
    this.finishLine,
    this.splitLines,
    this.corners,
    this.sampleDrivingLine,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['track_id'] = Variable<String>(trackId);
    map['name'] = Variable<String>(name);
    map['is_default'] = Variable<bool>(isDefault);
    map['official'] = Variable<bool>(official);
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    map['has_sessions'] = Variable<bool>(hasSessions);
    if (!nullToAbsent || lengthM != null) {
      map['length_m'] = Variable<double>(lengthM);
    }
    if (!nullToAbsent || direction != null) {
      map['direction'] = Variable<String>(direction);
    }
    if (!nullToAbsent || startLine != null) {
      map['start_line'] = Variable<String>(startLine);
    }
    if (!nullToAbsent || finishLine != null) {
      map['finish_line'] = Variable<String>(finishLine);
    }
    if (!nullToAbsent || splitLines != null) {
      map['split_lines'] = Variable<String>(splitLines);
    }
    if (!nullToAbsent || corners != null) {
      map['corners'] = Variable<String>(corners);
    }
    if (!nullToAbsent || sampleDrivingLine != null) {
      map['sample_driving_line'] = Variable<String>(sampleDrivingLine);
    }
    return map;
  }

  TrackConfigRowsCompanion toCompanion(bool nullToAbsent) {
    return TrackConfigRowsCompanion(
      id: Value(id),
      trackId: Value(trackId),
      name: Value(name),
      isDefault: Value(isDefault),
      official: Value(official),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      hasSessions: Value(hasSessions),
      lengthM: lengthM == null && nullToAbsent
          ? const Value.absent()
          : Value(lengthM),
      direction: direction == null && nullToAbsent
          ? const Value.absent()
          : Value(direction),
      startLine: startLine == null && nullToAbsent
          ? const Value.absent()
          : Value(startLine),
      finishLine: finishLine == null && nullToAbsent
          ? const Value.absent()
          : Value(finishLine),
      splitLines: splitLines == null && nullToAbsent
          ? const Value.absent()
          : Value(splitLines),
      corners: corners == null && nullToAbsent
          ? const Value.absent()
          : Value(corners),
      sampleDrivingLine: sampleDrivingLine == null && nullToAbsent
          ? const Value.absent()
          : Value(sampleDrivingLine),
    );
  }

  factory TrackConfigRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackConfigRow(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      name: serializer.fromJson<String>(json['name']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      official: serializer.fromJson<bool>(json['official']),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
      hasSessions: serializer.fromJson<bool>(json['hasSessions']),
      lengthM: serializer.fromJson<double?>(json['lengthM']),
      direction: serializer.fromJson<String?>(json['direction']),
      startLine: serializer.fromJson<String?>(json['startLine']),
      finishLine: serializer.fromJson<String?>(json['finishLine']),
      splitLines: serializer.fromJson<String?>(json['splitLines']),
      corners: serializer.fromJson<String?>(json['corners']),
      sampleDrivingLine: serializer.fromJson<String?>(
        json['sampleDrivingLine'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String>(trackId),
      'name': serializer.toJson<String>(name),
      'isDefault': serializer.toJson<bool>(isDefault),
      'official': serializer.toJson<bool>(official),
      'createdBy': serializer.toJson<String?>(createdBy),
      'hasSessions': serializer.toJson<bool>(hasSessions),
      'lengthM': serializer.toJson<double?>(lengthM),
      'direction': serializer.toJson<String?>(direction),
      'startLine': serializer.toJson<String?>(startLine),
      'finishLine': serializer.toJson<String?>(finishLine),
      'splitLines': serializer.toJson<String?>(splitLines),
      'corners': serializer.toJson<String?>(corners),
      'sampleDrivingLine': serializer.toJson<String?>(sampleDrivingLine),
    };
  }

  TrackConfigRow copyWith({
    String? id,
    String? trackId,
    String? name,
    bool? isDefault,
    bool? official,
    Value<String?> createdBy = const Value.absent(),
    bool? hasSessions,
    Value<double?> lengthM = const Value.absent(),
    Value<String?> direction = const Value.absent(),
    Value<String?> startLine = const Value.absent(),
    Value<String?> finishLine = const Value.absent(),
    Value<String?> splitLines = const Value.absent(),
    Value<String?> corners = const Value.absent(),
    Value<String?> sampleDrivingLine = const Value.absent(),
  }) => TrackConfigRow(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    name: name ?? this.name,
    isDefault: isDefault ?? this.isDefault,
    official: official ?? this.official,
    createdBy: createdBy.present ? createdBy.value : this.createdBy,
    hasSessions: hasSessions ?? this.hasSessions,
    lengthM: lengthM.present ? lengthM.value : this.lengthM,
    direction: direction.present ? direction.value : this.direction,
    startLine: startLine.present ? startLine.value : this.startLine,
    finishLine: finishLine.present ? finishLine.value : this.finishLine,
    splitLines: splitLines.present ? splitLines.value : this.splitLines,
    corners: corners.present ? corners.value : this.corners,
    sampleDrivingLine: sampleDrivingLine.present
        ? sampleDrivingLine.value
        : this.sampleDrivingLine,
  );
  TrackConfigRow copyWithCompanion(TrackConfigRowsCompanion data) {
    return TrackConfigRow(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      name: data.name.present ? data.name.value : this.name,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      official: data.official.present ? data.official.value : this.official,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      hasSessions: data.hasSessions.present
          ? data.hasSessions.value
          : this.hasSessions,
      lengthM: data.lengthM.present ? data.lengthM.value : this.lengthM,
      direction: data.direction.present ? data.direction.value : this.direction,
      startLine: data.startLine.present ? data.startLine.value : this.startLine,
      finishLine: data.finishLine.present
          ? data.finishLine.value
          : this.finishLine,
      splitLines: data.splitLines.present
          ? data.splitLines.value
          : this.splitLines,
      corners: data.corners.present ? data.corners.value : this.corners,
      sampleDrivingLine: data.sampleDrivingLine.present
          ? data.sampleDrivingLine.value
          : this.sampleDrivingLine,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackConfigRow(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('name: $name, ')
          ..write('isDefault: $isDefault, ')
          ..write('official: $official, ')
          ..write('createdBy: $createdBy, ')
          ..write('hasSessions: $hasSessions, ')
          ..write('lengthM: $lengthM, ')
          ..write('direction: $direction, ')
          ..write('startLine: $startLine, ')
          ..write('finishLine: $finishLine, ')
          ..write('splitLines: $splitLines, ')
          ..write('corners: $corners, ')
          ..write('sampleDrivingLine: $sampleDrivingLine')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    trackId,
    name,
    isDefault,
    official,
    createdBy,
    hasSessions,
    lengthM,
    direction,
    startLine,
    finishLine,
    splitLines,
    corners,
    sampleDrivingLine,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackConfigRow &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.name == this.name &&
          other.isDefault == this.isDefault &&
          other.official == this.official &&
          other.createdBy == this.createdBy &&
          other.hasSessions == this.hasSessions &&
          other.lengthM == this.lengthM &&
          other.direction == this.direction &&
          other.startLine == this.startLine &&
          other.finishLine == this.finishLine &&
          other.splitLines == this.splitLines &&
          other.corners == this.corners &&
          other.sampleDrivingLine == this.sampleDrivingLine);
}

class TrackConfigRowsCompanion extends UpdateCompanion<TrackConfigRow> {
  final Value<String> id;
  final Value<String> trackId;
  final Value<String> name;
  final Value<bool> isDefault;
  final Value<bool> official;
  final Value<String?> createdBy;
  final Value<bool> hasSessions;
  final Value<double?> lengthM;
  final Value<String?> direction;
  final Value<String?> startLine;
  final Value<String?> finishLine;
  final Value<String?> splitLines;
  final Value<String?> corners;
  final Value<String?> sampleDrivingLine;
  final Value<int> rowid;
  const TrackConfigRowsCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.name = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.official = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.hasSessions = const Value.absent(),
    this.lengthM = const Value.absent(),
    this.direction = const Value.absent(),
    this.startLine = const Value.absent(),
    this.finishLine = const Value.absent(),
    this.splitLines = const Value.absent(),
    this.corners = const Value.absent(),
    this.sampleDrivingLine = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackConfigRowsCompanion.insert({
    required String id,
    required String trackId,
    required String name,
    this.isDefault = const Value.absent(),
    this.official = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.hasSessions = const Value.absent(),
    this.lengthM = const Value.absent(),
    this.direction = const Value.absent(),
    this.startLine = const Value.absent(),
    this.finishLine = const Value.absent(),
    this.splitLines = const Value.absent(),
    this.corners = const Value.absent(),
    this.sampleDrivingLine = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackId = Value(trackId),
       name = Value(name);
  static Insertable<TrackConfigRow> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<String>? name,
    Expression<bool>? isDefault,
    Expression<bool>? official,
    Expression<String>? createdBy,
    Expression<bool>? hasSessions,
    Expression<double>? lengthM,
    Expression<String>? direction,
    Expression<String>? startLine,
    Expression<String>? finishLine,
    Expression<String>? splitLines,
    Expression<String>? corners,
    Expression<String>? sampleDrivingLine,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (name != null) 'name': name,
      if (isDefault != null) 'is_default': isDefault,
      if (official != null) 'official': official,
      if (createdBy != null) 'created_by': createdBy,
      if (hasSessions != null) 'has_sessions': hasSessions,
      if (lengthM != null) 'length_m': lengthM,
      if (direction != null) 'direction': direction,
      if (startLine != null) 'start_line': startLine,
      if (finishLine != null) 'finish_line': finishLine,
      if (splitLines != null) 'split_lines': splitLines,
      if (corners != null) 'corners': corners,
      if (sampleDrivingLine != null) 'sample_driving_line': sampleDrivingLine,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackConfigRowsCompanion copyWith({
    Value<String>? id,
    Value<String>? trackId,
    Value<String>? name,
    Value<bool>? isDefault,
    Value<bool>? official,
    Value<String?>? createdBy,
    Value<bool>? hasSessions,
    Value<double?>? lengthM,
    Value<String?>? direction,
    Value<String?>? startLine,
    Value<String?>? finishLine,
    Value<String?>? splitLines,
    Value<String?>? corners,
    Value<String?>? sampleDrivingLine,
    Value<int>? rowid,
  }) {
    return TrackConfigRowsCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      name: name ?? this.name,
      isDefault: isDefault ?? this.isDefault,
      official: official ?? this.official,
      createdBy: createdBy ?? this.createdBy,
      hasSessions: hasSessions ?? this.hasSessions,
      lengthM: lengthM ?? this.lengthM,
      direction: direction ?? this.direction,
      startLine: startLine ?? this.startLine,
      finishLine: finishLine ?? this.finishLine,
      splitLines: splitLines ?? this.splitLines,
      corners: corners ?? this.corners,
      sampleDrivingLine: sampleDrivingLine ?? this.sampleDrivingLine,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (official.present) {
      map['official'] = Variable<bool>(official.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (hasSessions.present) {
      map['has_sessions'] = Variable<bool>(hasSessions.value);
    }
    if (lengthM.present) {
      map['length_m'] = Variable<double>(lengthM.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (startLine.present) {
      map['start_line'] = Variable<String>(startLine.value);
    }
    if (finishLine.present) {
      map['finish_line'] = Variable<String>(finishLine.value);
    }
    if (splitLines.present) {
      map['split_lines'] = Variable<String>(splitLines.value);
    }
    if (corners.present) {
      map['corners'] = Variable<String>(corners.value);
    }
    if (sampleDrivingLine.present) {
      map['sample_driving_line'] = Variable<String>(sampleDrivingLine.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackConfigRowsCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('name: $name, ')
          ..write('isDefault: $isDefault, ')
          ..write('official: $official, ')
          ..write('createdBy: $createdBy, ')
          ..write('hasSessions: $hasSessions, ')
          ..write('lengthM: $lengthM, ')
          ..write('direction: $direction, ')
          ..write('startLine: $startLine, ')
          ..write('finishLine: $finishLine, ')
          ..write('splitLines: $splitLines, ')
          ..write('corners: $corners, ')
          ..write('sampleDrivingLine: $sampleDrivingLine, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionRowsTable extends SessionRows
    with TableInfo<$SessionRowsTable, SessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackConfigIdMeta = const VerificationMeta(
    'trackConfigId',
  );
  @override
  late final GeneratedColumn<String> trackConfigId = GeneratedColumn<String>(
    'track_config_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sessionTypeMeta = const VerificationMeta(
    'sessionType',
  );
  @override
  late final GeneratedColumn<String> sessionType = GeneratedColumn<String>(
    'session_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isPersonalBestMeta = const VerificationMeta(
    'isPersonalBest',
  );
  @override
  late final GeneratedColumn<bool> isPersonalBest = GeneratedColumn<bool>(
    'is_personal_best',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_personal_best" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _summaryStatusMeta = const VerificationMeta(
    'summaryStatus',
  );
  @override
  late final GeneratedColumn<String> summaryStatus = GeneratedColumn<String>(
    'summary_status',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _summaryAttemptsMeta = const VerificationMeta(
    'summaryAttempts',
  );
  @override
  late final GeneratedColumn<int> summaryAttempts = GeneratedColumn<int>(
    'summary_attempts',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    trackConfigId,
    status,
    sessionType,
    isPersonalBest,
    summaryStatus,
    summaryAttempts,
    startedAt,
    endedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('track_config_id')) {
      context.handle(
        _trackConfigIdMeta,
        trackConfigId.isAcceptableOrUnknown(
          data['track_config_id']!,
          _trackConfigIdMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('session_type')) {
      context.handle(
        _sessionTypeMeta,
        sessionType.isAcceptableOrUnknown(
          data['session_type']!,
          _sessionTypeMeta,
        ),
      );
    }
    if (data.containsKey('is_personal_best')) {
      context.handle(
        _isPersonalBestMeta,
        isPersonalBest.isAcceptableOrUnknown(
          data['is_personal_best']!,
          _isPersonalBestMeta,
        ),
      );
    }
    if (data.containsKey('summary_status')) {
      context.handle(
        _summaryStatusMeta,
        summaryStatus.isAcceptableOrUnknown(
          data['summary_status']!,
          _summaryStatusMeta,
        ),
      );
    }
    if (data.containsKey('summary_attempts')) {
      context.handle(
        _summaryAttemptsMeta,
        summaryAttempts.isAcceptableOrUnknown(
          data['summary_attempts']!,
          _summaryAttemptsMeta,
        ),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      trackConfigId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_config_id'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      ),
      sessionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_type'],
      ),
      isPersonalBest: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_personal_best'],
      )!,
      summaryStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_status'],
      ),
      summaryAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}summary_attempts'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      ),
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      ),
    );
  }

  @override
  $SessionRowsTable createAlias(String alias) {
    return $SessionRowsTable(attachedDatabase, alias);
  }
}

class SessionRow extends DataClass implements Insertable<SessionRow> {
  final String id;
  final String userId;

  /// Nullable on the wire and here: the session manager only tags a session
  /// with a config when GPS lands inside a known track's bounds, and the
  /// column is `ON DELETE SET NULL` upstream.
  final String? trackConfigId;

  /// `staging` / `active` / `closed` / `historical`, stored denormalised so an
  /// unrecognised future value round-trips through an older build untouched —
  /// same reasoning as [TrackRows.trackType].
  final String? status;

  /// `circuit` / `hill_climb` / `free_drive` / `drag`, denormalised for the
  /// same reason as [status]. Nullable because this is a cache: a row synced
  /// before Perseus grew the column has none, and the next full sync fills it.
  final String? sessionType;

  /// The server's flag for the best session at its layout — see
  /// `ApiSession.isPersonalBest`.
  final bool isPersonalBest;

  /// `pending` / `processing` / `ready` / `failed`, denormalised for the same
  /// reason as [status]. This is what separates a session whose analysis is on
  /// its way from one that has none and never will — an absent summary alone
  /// cannot say which.
  final String? summaryStatus;

  /// Failed analysis attempts. Only ever read against
  /// `SummaryStatus.maxAttempts`, to tell a failure the server is still
  /// retrying from one it has given up on.
  final int? summaryAttempts;
  final DateTime? startedAt;

  /// Null while the session is still open.
  final DateTime? endedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  const SessionRow({
    required this.id,
    required this.userId,
    this.trackConfigId,
    this.status,
    this.sessionType,
    required this.isPersonalBest,
    this.summaryStatus,
    this.summaryAttempts,
    this.startedAt,
    this.endedAt,
    this.createdAt,
    this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    if (!nullToAbsent || trackConfigId != null) {
      map['track_config_id'] = Variable<String>(trackConfigId);
    }
    if (!nullToAbsent || status != null) {
      map['status'] = Variable<String>(status);
    }
    if (!nullToAbsent || sessionType != null) {
      map['session_type'] = Variable<String>(sessionType);
    }
    map['is_personal_best'] = Variable<bool>(isPersonalBest);
    if (!nullToAbsent || summaryStatus != null) {
      map['summary_status'] = Variable<String>(summaryStatus);
    }
    if (!nullToAbsent || summaryAttempts != null) {
      map['summary_attempts'] = Variable<int>(summaryAttempts);
    }
    if (!nullToAbsent || startedAt != null) {
      map['started_at'] = Variable<DateTime>(startedAt);
    }
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    if (!nullToAbsent || createdAt != null) {
      map['created_at'] = Variable<DateTime>(createdAt);
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<DateTime>(updatedAt);
    }
    return map;
  }

  SessionRowsCompanion toCompanion(bool nullToAbsent) {
    return SessionRowsCompanion(
      id: Value(id),
      userId: Value(userId),
      trackConfigId: trackConfigId == null && nullToAbsent
          ? const Value.absent()
          : Value(trackConfigId),
      status: status == null && nullToAbsent
          ? const Value.absent()
          : Value(status),
      sessionType: sessionType == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionType),
      isPersonalBest: Value(isPersonalBest),
      summaryStatus: summaryStatus == null && nullToAbsent
          ? const Value.absent()
          : Value(summaryStatus),
      summaryAttempts: summaryAttempts == null && nullToAbsent
          ? const Value.absent()
          : Value(summaryAttempts),
      startedAt: startedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      createdAt: createdAt == null && nullToAbsent
          ? const Value.absent()
          : Value(createdAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
    );
  }

  factory SessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionRow(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      trackConfigId: serializer.fromJson<String?>(json['trackConfigId']),
      status: serializer.fromJson<String?>(json['status']),
      sessionType: serializer.fromJson<String?>(json['sessionType']),
      isPersonalBest: serializer.fromJson<bool>(json['isPersonalBest']),
      summaryStatus: serializer.fromJson<String?>(json['summaryStatus']),
      summaryAttempts: serializer.fromJson<int?>(json['summaryAttempts']),
      startedAt: serializer.fromJson<DateTime?>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      createdAt: serializer.fromJson<DateTime?>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime?>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'trackConfigId': serializer.toJson<String?>(trackConfigId),
      'status': serializer.toJson<String?>(status),
      'sessionType': serializer.toJson<String?>(sessionType),
      'isPersonalBest': serializer.toJson<bool>(isPersonalBest),
      'summaryStatus': serializer.toJson<String?>(summaryStatus),
      'summaryAttempts': serializer.toJson<int?>(summaryAttempts),
      'startedAt': serializer.toJson<DateTime?>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'createdAt': serializer.toJson<DateTime?>(createdAt),
      'updatedAt': serializer.toJson<DateTime?>(updatedAt),
    };
  }

  SessionRow copyWith({
    String? id,
    String? userId,
    Value<String?> trackConfigId = const Value.absent(),
    Value<String?> status = const Value.absent(),
    Value<String?> sessionType = const Value.absent(),
    bool? isPersonalBest,
    Value<String?> summaryStatus = const Value.absent(),
    Value<int?> summaryAttempts = const Value.absent(),
    Value<DateTime?> startedAt = const Value.absent(),
    Value<DateTime?> endedAt = const Value.absent(),
    Value<DateTime?> createdAt = const Value.absent(),
    Value<DateTime?> updatedAt = const Value.absent(),
  }) => SessionRow(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    trackConfigId: trackConfigId.present
        ? trackConfigId.value
        : this.trackConfigId,
    status: status.present ? status.value : this.status,
    sessionType: sessionType.present ? sessionType.value : this.sessionType,
    isPersonalBest: isPersonalBest ?? this.isPersonalBest,
    summaryStatus: summaryStatus.present
        ? summaryStatus.value
        : this.summaryStatus,
    summaryAttempts: summaryAttempts.present
        ? summaryAttempts.value
        : this.summaryAttempts,
    startedAt: startedAt.present ? startedAt.value : this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    createdAt: createdAt.present ? createdAt.value : this.createdAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
  );
  SessionRow copyWithCompanion(SessionRowsCompanion data) {
    return SessionRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      trackConfigId: data.trackConfigId.present
          ? data.trackConfigId.value
          : this.trackConfigId,
      status: data.status.present ? data.status.value : this.status,
      sessionType: data.sessionType.present
          ? data.sessionType.value
          : this.sessionType,
      isPersonalBest: data.isPersonalBest.present
          ? data.isPersonalBest.value
          : this.isPersonalBest,
      summaryStatus: data.summaryStatus.present
          ? data.summaryStatus.value
          : this.summaryStatus,
      summaryAttempts: data.summaryAttempts.present
          ? data.summaryAttempts.value
          : this.summaryAttempts,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('trackConfigId: $trackConfigId, ')
          ..write('status: $status, ')
          ..write('sessionType: $sessionType, ')
          ..write('isPersonalBest: $isPersonalBest, ')
          ..write('summaryStatus: $summaryStatus, ')
          ..write('summaryAttempts: $summaryAttempts, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    trackConfigId,
    status,
    sessionType,
    isPersonalBest,
    summaryStatus,
    summaryAttempts,
    startedAt,
    endedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.trackConfigId == this.trackConfigId &&
          other.status == this.status &&
          other.sessionType == this.sessionType &&
          other.isPersonalBest == this.isPersonalBest &&
          other.summaryStatus == this.summaryStatus &&
          other.summaryAttempts == this.summaryAttempts &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class SessionRowsCompanion extends UpdateCompanion<SessionRow> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String?> trackConfigId;
  final Value<String?> status;
  final Value<String?> sessionType;
  final Value<bool> isPersonalBest;
  final Value<String?> summaryStatus;
  final Value<int?> summaryAttempts;
  final Value<DateTime?> startedAt;
  final Value<DateTime?> endedAt;
  final Value<DateTime?> createdAt;
  final Value<DateTime?> updatedAt;
  final Value<int> rowid;
  const SessionRowsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.trackConfigId = const Value.absent(),
    this.status = const Value.absent(),
    this.sessionType = const Value.absent(),
    this.isPersonalBest = const Value.absent(),
    this.summaryStatus = const Value.absent(),
    this.summaryAttempts = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionRowsCompanion.insert({
    required String id,
    required String userId,
    this.trackConfigId = const Value.absent(),
    this.status = const Value.absent(),
    this.sessionType = const Value.absent(),
    this.isPersonalBest = const Value.absent(),
    this.summaryStatus = const Value.absent(),
    this.summaryAttempts = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId);
  static Insertable<SessionRow> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? trackConfigId,
    Expression<String>? status,
    Expression<String>? sessionType,
    Expression<bool>? isPersonalBest,
    Expression<String>? summaryStatus,
    Expression<int>? summaryAttempts,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (trackConfigId != null) 'track_config_id': trackConfigId,
      if (status != null) 'status': status,
      if (sessionType != null) 'session_type': sessionType,
      if (isPersonalBest != null) 'is_personal_best': isPersonalBest,
      if (summaryStatus != null) 'summary_status': summaryStatus,
      if (summaryAttempts != null) 'summary_attempts': summaryAttempts,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionRowsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String?>? trackConfigId,
    Value<String?>? status,
    Value<String?>? sessionType,
    Value<bool>? isPersonalBest,
    Value<String?>? summaryStatus,
    Value<int?>? summaryAttempts,
    Value<DateTime?>? startedAt,
    Value<DateTime?>? endedAt,
    Value<DateTime?>? createdAt,
    Value<DateTime?>? updatedAt,
    Value<int>? rowid,
  }) {
    return SessionRowsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      trackConfigId: trackConfigId ?? this.trackConfigId,
      status: status ?? this.status,
      sessionType: sessionType ?? this.sessionType,
      isPersonalBest: isPersonalBest ?? this.isPersonalBest,
      summaryStatus: summaryStatus ?? this.summaryStatus,
      summaryAttempts: summaryAttempts ?? this.summaryAttempts,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (trackConfigId.present) {
      map['track_config_id'] = Variable<String>(trackConfigId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (sessionType.present) {
      map['session_type'] = Variable<String>(sessionType.value);
    }
    if (isPersonalBest.present) {
      map['is_personal_best'] = Variable<bool>(isPersonalBest.value);
    }
    if (summaryStatus.present) {
      map['summary_status'] = Variable<String>(summaryStatus.value);
    }
    if (summaryAttempts.present) {
      map['summary_attempts'] = Variable<int>(summaryAttempts.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionRowsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('trackConfigId: $trackConfigId, ')
          ..write('status: $status, ')
          ..write('sessionType: $sessionType, ')
          ..write('isPersonalBest: $isPersonalBest, ')
          ..write('summaryStatus: $summaryStatus, ')
          ..write('summaryAttempts: $summaryAttempts, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionSummaryRowsTable extends SessionSummaryRows
    with TableInfo<$SessionSummaryRowsTable, SessionSummaryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionSummaryRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES session_rows (id)',
    ),
  );
  static const VerificationMeta _detailedMeta = const VerificationMeta(
    'detailed',
  );
  @override
  late final GeneratedColumn<bool> detailed = GeneratedColumn<bool>(
    'detailed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("detailed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _bestLapMsMeta = const VerificationMeta(
    'bestLapMs',
  );
  @override
  late final GeneratedColumn<int> bestLapMs = GeneratedColumn<int>(
    'best_lap_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _avgLapMsMeta = const VerificationMeta(
    'avgLapMs',
  );
  @override
  late final GeneratedColumn<int> avgLapMs = GeneratedColumn<int>(
    'avg_lap_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lapCountMeta = const VerificationMeta(
    'lapCount',
  );
  @override
  late final GeneratedColumn<int> lapCount = GeneratedColumn<int>(
    'lap_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalTimeMsMeta = const VerificationMeta(
    'totalTimeMs',
  );
  @override
  late final GeneratedColumn<int> totalTimeMs = GeneratedColumn<int>(
    'total_time_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _topSpeedMphMeta = const VerificationMeta(
    'topSpeedMph',
  );
  @override
  late final GeneratedColumn<double> topSpeedMph = GeneratedColumn<double>(
    'top_speed_mph',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _topAccelGMeta = const VerificationMeta(
    'topAccelG',
  );
  @override
  late final GeneratedColumn<double> topAccelG = GeneratedColumn<double>(
    'top_accel_g',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalDistanceMMeta = const VerificationMeta(
    'totalDistanceM',
  );
  @override
  late final GeneratedColumn<double> totalDistanceM = GeneratedColumn<double>(
    'total_distance_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _avgSpeedMphMeta = const VerificationMeta(
    'avgSpeedMph',
  );
  @override
  late final GeneratedColumn<double> avgSpeedMph = GeneratedColumn<double>(
    'avg_speed_mph',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxLatGMeta = const VerificationMeta(
    'maxLatG',
  );
  @override
  late final GeneratedColumn<double> maxLatG = GeneratedColumn<double>(
    'max_lat_g',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxLongGMeta = const VerificationMeta(
    'maxLongG',
  );
  @override
  late final GeneratedColumn<double> maxLongG = GeneratedColumn<double>(
    'max_long_g',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _peakGMeta = const VerificationMeta('peakG');
  @override
  late final GeneratedColumn<double> peakG = GeneratedColumn<double>(
    'peak_g',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreVersionMeta = const VerificationMeta(
    'scoreVersion',
  );
  @override
  late final GeneratedColumn<int> scoreVersion = GeneratedColumn<int>(
    'score_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scorePaceMeta = const VerificationMeta(
    'scorePace',
  );
  @override
  late final GeneratedColumn<double> scorePace = GeneratedColumn<double>(
    'score_pace',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreConsistencyMeta = const VerificationMeta(
    'scoreConsistency',
  );
  @override
  late final GeneratedColumn<double> scoreConsistency = GeneratedColumn<double>(
    'score_consistency',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreControlMeta = const VerificationMeta(
    'scoreControl',
  );
  @override
  late final GeneratedColumn<double> scoreControl = GeneratedColumn<double>(
    'score_control',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreExecutionMeta = const VerificationMeta(
    'scoreExecution',
  );
  @override
  late final GeneratedColumn<double> scoreExecution = GeneratedColumn<double>(
    'score_execution',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _controlGripScoreMeta = const VerificationMeta(
    'controlGripScore',
  );
  @override
  late final GeneratedColumn<double> controlGripScore = GeneratedColumn<double>(
    'control_grip_score',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _controlSmoothScoreMeta =
      const VerificationMeta('controlSmoothScore');
  @override
  late final GeneratedColumn<double> controlSmoothScore =
      GeneratedColumn<double>(
        'control_smooth_score',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _scoreImprovementMeta = const VerificationMeta(
    'scoreImprovement',
  );
  @override
  late final GeneratedColumn<double> scoreImprovement = GeneratedColumn<double>(
    'score_improvement',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreOverallMeta = const VerificationMeta(
    'scoreOverall',
  );
  @override
  late final GeneratedColumn<double> scoreOverall = GeneratedColumn<double>(
    'score_overall',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreConfidenceMeta = const VerificationMeta(
    'scoreConfidence',
  );
  @override
  late final GeneratedColumn<double> scoreConfidence = GeneratedColumn<double>(
    'score_confidence',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreReasonsMeta = const VerificationMeta(
    'scoreReasons',
  );
  @override
  late final GeneratedColumn<String> scoreReasons = GeneratedColumn<String>(
    'score_reasons',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paceReferenceMsMeta = const VerificationMeta(
    'paceReferenceMs',
  );
  @override
  late final GeneratedColumn<int> paceReferenceMs = GeneratedColumn<int>(
    'pace_reference_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paceReferenceSourceMeta =
      const VerificationMeta('paceReferenceSource');
  @override
  late final GeneratedColumn<String> paceReferenceSource =
      GeneratedColumn<String>(
        'pace_reference_source',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _theoreticalBestMsMeta = const VerificationMeta(
    'theoreticalBestMs',
  );
  @override
  late final GeneratedColumn<int> theoreticalBestMs = GeneratedColumn<int>(
    'theoretical_best_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cleanLapCountMeta = const VerificationMeta(
    'cleanLapCount',
  );
  @override
  late final GeneratedColumn<int> cleanLapCount = GeneratedColumn<int>(
    'clean_lap_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _segmentCountMeta = const VerificationMeta(
    'segmentCount',
  );
  @override
  late final GeneratedColumn<int> segmentCount = GeneratedColumn<int>(
    'segment_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _segmentSourceMeta = const VerificationMeta(
    'segmentSource',
  );
  @override
  late final GeneratedColumn<String> segmentSource = GeneratedColumn<String>(
    'segment_source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cornerCountMeta = const VerificationMeta(
    'cornerCount',
  );
  @override
  late final GeneratedColumn<int> cornerCount = GeneratedColumn<int>(
    'corner_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _traceChannelsMeta = const VerificationMeta(
    'traceChannels',
  );
  @override
  late final GeneratedColumn<String> traceChannels = GeneratedColumn<String>(
    'trace_channels',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _computedAtMeta = const VerificationMeta(
    'computedAt',
  );
  @override
  late final GeneratedColumn<DateTime> computedAt = GeneratedColumn<DateTime>(
    'computed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    detailed,
    bestLapMs,
    avgLapMs,
    lapCount,
    totalTimeMs,
    topSpeedMph,
    topAccelG,
    totalDistanceM,
    durationMs,
    avgSpeedMph,
    maxLatG,
    maxLongG,
    peakG,
    scoreVersion,
    scorePace,
    scoreConsistency,
    scoreControl,
    scoreExecution,
    controlGripScore,
    controlSmoothScore,
    scoreImprovement,
    scoreOverall,
    scoreConfidence,
    scoreReasons,
    paceReferenceMs,
    paceReferenceSource,
    theoreticalBestMs,
    cleanLapCount,
    segmentCount,
    segmentSource,
    cornerCount,
    traceChannels,
    computedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_summary_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionSummaryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('detailed')) {
      context.handle(
        _detailedMeta,
        detailed.isAcceptableOrUnknown(data['detailed']!, _detailedMeta),
      );
    }
    if (data.containsKey('best_lap_ms')) {
      context.handle(
        _bestLapMsMeta,
        bestLapMs.isAcceptableOrUnknown(data['best_lap_ms']!, _bestLapMsMeta),
      );
    }
    if (data.containsKey('avg_lap_ms')) {
      context.handle(
        _avgLapMsMeta,
        avgLapMs.isAcceptableOrUnknown(data['avg_lap_ms']!, _avgLapMsMeta),
      );
    }
    if (data.containsKey('lap_count')) {
      context.handle(
        _lapCountMeta,
        lapCount.isAcceptableOrUnknown(data['lap_count']!, _lapCountMeta),
      );
    }
    if (data.containsKey('total_time_ms')) {
      context.handle(
        _totalTimeMsMeta,
        totalTimeMs.isAcceptableOrUnknown(
          data['total_time_ms']!,
          _totalTimeMsMeta,
        ),
      );
    }
    if (data.containsKey('top_speed_mph')) {
      context.handle(
        _topSpeedMphMeta,
        topSpeedMph.isAcceptableOrUnknown(
          data['top_speed_mph']!,
          _topSpeedMphMeta,
        ),
      );
    }
    if (data.containsKey('top_accel_g')) {
      context.handle(
        _topAccelGMeta,
        topAccelG.isAcceptableOrUnknown(data['top_accel_g']!, _topAccelGMeta),
      );
    }
    if (data.containsKey('total_distance_m')) {
      context.handle(
        _totalDistanceMMeta,
        totalDistanceM.isAcceptableOrUnknown(
          data['total_distance_m']!,
          _totalDistanceMMeta,
        ),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('avg_speed_mph')) {
      context.handle(
        _avgSpeedMphMeta,
        avgSpeedMph.isAcceptableOrUnknown(
          data['avg_speed_mph']!,
          _avgSpeedMphMeta,
        ),
      );
    }
    if (data.containsKey('max_lat_g')) {
      context.handle(
        _maxLatGMeta,
        maxLatG.isAcceptableOrUnknown(data['max_lat_g']!, _maxLatGMeta),
      );
    }
    if (data.containsKey('max_long_g')) {
      context.handle(
        _maxLongGMeta,
        maxLongG.isAcceptableOrUnknown(data['max_long_g']!, _maxLongGMeta),
      );
    }
    if (data.containsKey('peak_g')) {
      context.handle(
        _peakGMeta,
        peakG.isAcceptableOrUnknown(data['peak_g']!, _peakGMeta),
      );
    }
    if (data.containsKey('score_version')) {
      context.handle(
        _scoreVersionMeta,
        scoreVersion.isAcceptableOrUnknown(
          data['score_version']!,
          _scoreVersionMeta,
        ),
      );
    }
    if (data.containsKey('score_pace')) {
      context.handle(
        _scorePaceMeta,
        scorePace.isAcceptableOrUnknown(data['score_pace']!, _scorePaceMeta),
      );
    }
    if (data.containsKey('score_consistency')) {
      context.handle(
        _scoreConsistencyMeta,
        scoreConsistency.isAcceptableOrUnknown(
          data['score_consistency']!,
          _scoreConsistencyMeta,
        ),
      );
    }
    if (data.containsKey('score_control')) {
      context.handle(
        _scoreControlMeta,
        scoreControl.isAcceptableOrUnknown(
          data['score_control']!,
          _scoreControlMeta,
        ),
      );
    }
    if (data.containsKey('score_execution')) {
      context.handle(
        _scoreExecutionMeta,
        scoreExecution.isAcceptableOrUnknown(
          data['score_execution']!,
          _scoreExecutionMeta,
        ),
      );
    }
    if (data.containsKey('control_grip_score')) {
      context.handle(
        _controlGripScoreMeta,
        controlGripScore.isAcceptableOrUnknown(
          data['control_grip_score']!,
          _controlGripScoreMeta,
        ),
      );
    }
    if (data.containsKey('control_smooth_score')) {
      context.handle(
        _controlSmoothScoreMeta,
        controlSmoothScore.isAcceptableOrUnknown(
          data['control_smooth_score']!,
          _controlSmoothScoreMeta,
        ),
      );
    }
    if (data.containsKey('score_improvement')) {
      context.handle(
        _scoreImprovementMeta,
        scoreImprovement.isAcceptableOrUnknown(
          data['score_improvement']!,
          _scoreImprovementMeta,
        ),
      );
    }
    if (data.containsKey('score_overall')) {
      context.handle(
        _scoreOverallMeta,
        scoreOverall.isAcceptableOrUnknown(
          data['score_overall']!,
          _scoreOverallMeta,
        ),
      );
    }
    if (data.containsKey('score_confidence')) {
      context.handle(
        _scoreConfidenceMeta,
        scoreConfidence.isAcceptableOrUnknown(
          data['score_confidence']!,
          _scoreConfidenceMeta,
        ),
      );
    }
    if (data.containsKey('score_reasons')) {
      context.handle(
        _scoreReasonsMeta,
        scoreReasons.isAcceptableOrUnknown(
          data['score_reasons']!,
          _scoreReasonsMeta,
        ),
      );
    }
    if (data.containsKey('pace_reference_ms')) {
      context.handle(
        _paceReferenceMsMeta,
        paceReferenceMs.isAcceptableOrUnknown(
          data['pace_reference_ms']!,
          _paceReferenceMsMeta,
        ),
      );
    }
    if (data.containsKey('pace_reference_source')) {
      context.handle(
        _paceReferenceSourceMeta,
        paceReferenceSource.isAcceptableOrUnknown(
          data['pace_reference_source']!,
          _paceReferenceSourceMeta,
        ),
      );
    }
    if (data.containsKey('theoretical_best_ms')) {
      context.handle(
        _theoreticalBestMsMeta,
        theoreticalBestMs.isAcceptableOrUnknown(
          data['theoretical_best_ms']!,
          _theoreticalBestMsMeta,
        ),
      );
    }
    if (data.containsKey('clean_lap_count')) {
      context.handle(
        _cleanLapCountMeta,
        cleanLapCount.isAcceptableOrUnknown(
          data['clean_lap_count']!,
          _cleanLapCountMeta,
        ),
      );
    }
    if (data.containsKey('segment_count')) {
      context.handle(
        _segmentCountMeta,
        segmentCount.isAcceptableOrUnknown(
          data['segment_count']!,
          _segmentCountMeta,
        ),
      );
    }
    if (data.containsKey('segment_source')) {
      context.handle(
        _segmentSourceMeta,
        segmentSource.isAcceptableOrUnknown(
          data['segment_source']!,
          _segmentSourceMeta,
        ),
      );
    }
    if (data.containsKey('corner_count')) {
      context.handle(
        _cornerCountMeta,
        cornerCount.isAcceptableOrUnknown(
          data['corner_count']!,
          _cornerCountMeta,
        ),
      );
    }
    if (data.containsKey('trace_channels')) {
      context.handle(
        _traceChannelsMeta,
        traceChannels.isAcceptableOrUnknown(
          data['trace_channels']!,
          _traceChannelsMeta,
        ),
      );
    }
    if (data.containsKey('computed_at')) {
      context.handle(
        _computedAtMeta,
        computedAt.isAcceptableOrUnknown(data['computed_at']!, _computedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId};
  @override
  SessionSummaryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionSummaryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      ),
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      detailed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}detailed'],
      )!,
      bestLapMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}best_lap_ms'],
      ),
      avgLapMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}avg_lap_ms'],
      ),
      lapCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lap_count'],
      ),
      totalTimeMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_time_ms'],
      ),
      topSpeedMph: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}top_speed_mph'],
      ),
      topAccelG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}top_accel_g'],
      ),
      totalDistanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_distance_m'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      avgSpeedMph: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}avg_speed_mph'],
      ),
      maxLatG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}max_lat_g'],
      ),
      maxLongG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}max_long_g'],
      ),
      peakG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}peak_g'],
      ),
      scoreVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}score_version'],
      ),
      scorePace: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}score_pace'],
      ),
      scoreConsistency: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}score_consistency'],
      ),
      scoreControl: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}score_control'],
      ),
      scoreExecution: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}score_execution'],
      ),
      controlGripScore: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}control_grip_score'],
      ),
      controlSmoothScore: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}control_smooth_score'],
      ),
      scoreImprovement: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}score_improvement'],
      ),
      scoreOverall: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}score_overall'],
      ),
      scoreConfidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}score_confidence'],
      ),
      scoreReasons: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}score_reasons'],
      ),
      paceReferenceMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pace_reference_ms'],
      ),
      paceReferenceSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pace_reference_source'],
      ),
      theoreticalBestMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}theoretical_best_ms'],
      ),
      cleanLapCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}clean_lap_count'],
      ),
      segmentCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}segment_count'],
      ),
      segmentSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}segment_source'],
      ),
      cornerCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}corner_count'],
      ),
      traceChannels: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trace_channels'],
      ),
      computedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}computed_at'],
      ),
    );
  }

  @override
  $SessionSummaryRowsTable createAlias(String alias) {
    return $SessionSummaryRowsTable(attachedDatabase, alias);
  }
}

class SessionSummaryRow extends DataClass
    implements Insertable<SessionSummaryRow> {
  /// The summary row's own id, kept for parity with the wire model. Not the
  /// primary key here, and **nullable because the card projection has none** —
  /// a session whose summary has only ever arrived embedded in the list has
  /// nothing to put here, and inventing an id would be a lie the detail fetch
  /// would then have to overwrite.
  final String? id;
  final String sessionId;

  /// Whether this row holds the full analysis or only the card projection.
  ///
  /// Load-bearing rather than bookkeeping: the summary screen decides whether
  /// to fetch `/summary` by asking this. Without it, the projection written by
  /// every sync would look like a cache hit and the screen would render a
  /// scorecard with its sub-scores, reasons and theoretical best missing, with
  /// nothing left anywhere to notice the gap.
  final bool detailed;
  final int? bestLapMs;
  final int? avgLapMs;
  final int? lapCount;

  /// Sum of racing-lap durations, not wall-clock session length.
  final int? totalTimeMs;
  final double? topSpeedMph;

  /// 3-axis magnitude including gravity — see `ApiSessionSummary.topAccelG`.
  final double? topAccelG;

  /// Ground covered, the headline number for a free drive.
  final double? totalDistanceM;

  /// Elapsed first-to-last sample time, and distance over moving time. Only
  /// the detail route fills these.
  final int? durationMs;
  final double? avgSpeedMph;

  /// Peak load in the car's axes — see `ApiSessionSummary.maxLatG`.
  final double? maxLatG;
  final double? maxLongG;

  /// 95th-percentile load — see `ApiSessionSummary.peakG`.
  final double? peakG;

  /// Which generation of scorer produced these values — 1 legacy, 2 v1.5,
  /// 3 v2. Existing server rows were never backfilled, so a synced session
  /// keeps whatever version scored it.
  final int? scoreVersion;

  /// The four sub-scores and their headline, 0–10 and **genuinely nullable**.
  /// A null here is "not computable", never zero: the reason lives in
  /// [scoreReasons], and defaulting one of these to a number at any layer
  /// reintroduces the fabricated-5.0 bug scoring v2 exists to remove.
  ///
  /// `scorePerformance` and `scoreHandling` are gone. The first never carried
  /// a value; the second is superseded by [scoreControl] and is not cached
  /// even while the wire still sends it, so nothing downstream can read the
  /// deprecated name by habit.
  final double? scorePace;
  final double? scoreConsistency;
  final double? scoreControl;
  final double? scoreExecution;

  /// The two halves of [scoreControl], as the scorer sent them.
  final double? controlGripScore;
  final double? controlSmoothScore;
  final double? scoreImprovement;
  final double? scoreOverall;

  /// 0–1. Shown beside the scores, because a 9.4 from two laps of 3 Hz GPS is
  /// not the same claim as a 9.4 from twelve laps of 10 Hz.
  final double? scoreConfidence;

  /// `score_reasons` as its JSON object, verbatim.
  ///
  /// Text rather than a column per score for the same reason the OBD blob is
  /// text: the reason vocabulary is the server's to extend, and a column per
  /// value would mean a migration every time Perseus names a new one — while a
  /// reason this build doesn't recognise still round-trips and still reads as
  /// *an explanation exists*.
  final String? scoreReasons;

  /// What Pace was measured against, and which rung of the ladder produced it.
  final int? paceReferenceMs;
  final String? paceReferenceSource;

  /// The lap the segments say was available, and how many clean laps backed
  /// it. Null at a configuration with no segment geometry — the common case.
  final int? theoreticalBestMs;
  final int? cleanLapCount;
  final int? segmentCount;

  /// `split_lines` or `corners`, denormalised so an unrecognised future source
  /// round-trips through an older build — same reasoning as [SessionRows.status].
  final String? segmentSource;
  final int? cornerCount;

  /// `trace_channels` as a JSON array, NULL when the server never sent it.
  final String? traceChannels;
  final DateTime? computedAt;
  const SessionSummaryRow({
    this.id,
    required this.sessionId,
    required this.detailed,
    this.bestLapMs,
    this.avgLapMs,
    this.lapCount,
    this.totalTimeMs,
    this.topSpeedMph,
    this.topAccelG,
    this.totalDistanceM,
    this.durationMs,
    this.avgSpeedMph,
    this.maxLatG,
    this.maxLongG,
    this.peakG,
    this.scoreVersion,
    this.scorePace,
    this.scoreConsistency,
    this.scoreControl,
    this.scoreExecution,
    this.controlGripScore,
    this.controlSmoothScore,
    this.scoreImprovement,
    this.scoreOverall,
    this.scoreConfidence,
    this.scoreReasons,
    this.paceReferenceMs,
    this.paceReferenceSource,
    this.theoreticalBestMs,
    this.cleanLapCount,
    this.segmentCount,
    this.segmentSource,
    this.cornerCount,
    this.traceChannels,
    this.computedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<String>(id);
    }
    map['session_id'] = Variable<String>(sessionId);
    map['detailed'] = Variable<bool>(detailed);
    if (!nullToAbsent || bestLapMs != null) {
      map['best_lap_ms'] = Variable<int>(bestLapMs);
    }
    if (!nullToAbsent || avgLapMs != null) {
      map['avg_lap_ms'] = Variable<int>(avgLapMs);
    }
    if (!nullToAbsent || lapCount != null) {
      map['lap_count'] = Variable<int>(lapCount);
    }
    if (!nullToAbsent || totalTimeMs != null) {
      map['total_time_ms'] = Variable<int>(totalTimeMs);
    }
    if (!nullToAbsent || topSpeedMph != null) {
      map['top_speed_mph'] = Variable<double>(topSpeedMph);
    }
    if (!nullToAbsent || topAccelG != null) {
      map['top_accel_g'] = Variable<double>(topAccelG);
    }
    if (!nullToAbsent || totalDistanceM != null) {
      map['total_distance_m'] = Variable<double>(totalDistanceM);
    }
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    if (!nullToAbsent || avgSpeedMph != null) {
      map['avg_speed_mph'] = Variable<double>(avgSpeedMph);
    }
    if (!nullToAbsent || maxLatG != null) {
      map['max_lat_g'] = Variable<double>(maxLatG);
    }
    if (!nullToAbsent || maxLongG != null) {
      map['max_long_g'] = Variable<double>(maxLongG);
    }
    if (!nullToAbsent || peakG != null) {
      map['peak_g'] = Variable<double>(peakG);
    }
    if (!nullToAbsent || scoreVersion != null) {
      map['score_version'] = Variable<int>(scoreVersion);
    }
    if (!nullToAbsent || scorePace != null) {
      map['score_pace'] = Variable<double>(scorePace);
    }
    if (!nullToAbsent || scoreConsistency != null) {
      map['score_consistency'] = Variable<double>(scoreConsistency);
    }
    if (!nullToAbsent || scoreControl != null) {
      map['score_control'] = Variable<double>(scoreControl);
    }
    if (!nullToAbsent || scoreExecution != null) {
      map['score_execution'] = Variable<double>(scoreExecution);
    }
    if (!nullToAbsent || controlGripScore != null) {
      map['control_grip_score'] = Variable<double>(controlGripScore);
    }
    if (!nullToAbsent || controlSmoothScore != null) {
      map['control_smooth_score'] = Variable<double>(controlSmoothScore);
    }
    if (!nullToAbsent || scoreImprovement != null) {
      map['score_improvement'] = Variable<double>(scoreImprovement);
    }
    if (!nullToAbsent || scoreOverall != null) {
      map['score_overall'] = Variable<double>(scoreOverall);
    }
    if (!nullToAbsent || scoreConfidence != null) {
      map['score_confidence'] = Variable<double>(scoreConfidence);
    }
    if (!nullToAbsent || scoreReasons != null) {
      map['score_reasons'] = Variable<String>(scoreReasons);
    }
    if (!nullToAbsent || paceReferenceMs != null) {
      map['pace_reference_ms'] = Variable<int>(paceReferenceMs);
    }
    if (!nullToAbsent || paceReferenceSource != null) {
      map['pace_reference_source'] = Variable<String>(paceReferenceSource);
    }
    if (!nullToAbsent || theoreticalBestMs != null) {
      map['theoretical_best_ms'] = Variable<int>(theoreticalBestMs);
    }
    if (!nullToAbsent || cleanLapCount != null) {
      map['clean_lap_count'] = Variable<int>(cleanLapCount);
    }
    if (!nullToAbsent || segmentCount != null) {
      map['segment_count'] = Variable<int>(segmentCount);
    }
    if (!nullToAbsent || segmentSource != null) {
      map['segment_source'] = Variable<String>(segmentSource);
    }
    if (!nullToAbsent || cornerCount != null) {
      map['corner_count'] = Variable<int>(cornerCount);
    }
    if (!nullToAbsent || traceChannels != null) {
      map['trace_channels'] = Variable<String>(traceChannels);
    }
    if (!nullToAbsent || computedAt != null) {
      map['computed_at'] = Variable<DateTime>(computedAt);
    }
    return map;
  }

  SessionSummaryRowsCompanion toCompanion(bool nullToAbsent) {
    return SessionSummaryRowsCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      sessionId: Value(sessionId),
      detailed: Value(detailed),
      bestLapMs: bestLapMs == null && nullToAbsent
          ? const Value.absent()
          : Value(bestLapMs),
      avgLapMs: avgLapMs == null && nullToAbsent
          ? const Value.absent()
          : Value(avgLapMs),
      lapCount: lapCount == null && nullToAbsent
          ? const Value.absent()
          : Value(lapCount),
      totalTimeMs: totalTimeMs == null && nullToAbsent
          ? const Value.absent()
          : Value(totalTimeMs),
      topSpeedMph: topSpeedMph == null && nullToAbsent
          ? const Value.absent()
          : Value(topSpeedMph),
      topAccelG: topAccelG == null && nullToAbsent
          ? const Value.absent()
          : Value(topAccelG),
      totalDistanceM: totalDistanceM == null && nullToAbsent
          ? const Value.absent()
          : Value(totalDistanceM),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      avgSpeedMph: avgSpeedMph == null && nullToAbsent
          ? const Value.absent()
          : Value(avgSpeedMph),
      maxLatG: maxLatG == null && nullToAbsent
          ? const Value.absent()
          : Value(maxLatG),
      maxLongG: maxLongG == null && nullToAbsent
          ? const Value.absent()
          : Value(maxLongG),
      peakG: peakG == null && nullToAbsent
          ? const Value.absent()
          : Value(peakG),
      scoreVersion: scoreVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreVersion),
      scorePace: scorePace == null && nullToAbsent
          ? const Value.absent()
          : Value(scorePace),
      scoreConsistency: scoreConsistency == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreConsistency),
      scoreControl: scoreControl == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreControl),
      scoreExecution: scoreExecution == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreExecution),
      controlGripScore: controlGripScore == null && nullToAbsent
          ? const Value.absent()
          : Value(controlGripScore),
      controlSmoothScore: controlSmoothScore == null && nullToAbsent
          ? const Value.absent()
          : Value(controlSmoothScore),
      scoreImprovement: scoreImprovement == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreImprovement),
      scoreOverall: scoreOverall == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreOverall),
      scoreConfidence: scoreConfidence == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreConfidence),
      scoreReasons: scoreReasons == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreReasons),
      paceReferenceMs: paceReferenceMs == null && nullToAbsent
          ? const Value.absent()
          : Value(paceReferenceMs),
      paceReferenceSource: paceReferenceSource == null && nullToAbsent
          ? const Value.absent()
          : Value(paceReferenceSource),
      theoreticalBestMs: theoreticalBestMs == null && nullToAbsent
          ? const Value.absent()
          : Value(theoreticalBestMs),
      cleanLapCount: cleanLapCount == null && nullToAbsent
          ? const Value.absent()
          : Value(cleanLapCount),
      segmentCount: segmentCount == null && nullToAbsent
          ? const Value.absent()
          : Value(segmentCount),
      segmentSource: segmentSource == null && nullToAbsent
          ? const Value.absent()
          : Value(segmentSource),
      cornerCount: cornerCount == null && nullToAbsent
          ? const Value.absent()
          : Value(cornerCount),
      traceChannels: traceChannels == null && nullToAbsent
          ? const Value.absent()
          : Value(traceChannels),
      computedAt: computedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(computedAt),
    );
  }

  factory SessionSummaryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionSummaryRow(
      id: serializer.fromJson<String?>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      detailed: serializer.fromJson<bool>(json['detailed']),
      bestLapMs: serializer.fromJson<int?>(json['bestLapMs']),
      avgLapMs: serializer.fromJson<int?>(json['avgLapMs']),
      lapCount: serializer.fromJson<int?>(json['lapCount']),
      totalTimeMs: serializer.fromJson<int?>(json['totalTimeMs']),
      topSpeedMph: serializer.fromJson<double?>(json['topSpeedMph']),
      topAccelG: serializer.fromJson<double?>(json['topAccelG']),
      totalDistanceM: serializer.fromJson<double?>(json['totalDistanceM']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      avgSpeedMph: serializer.fromJson<double?>(json['avgSpeedMph']),
      maxLatG: serializer.fromJson<double?>(json['maxLatG']),
      maxLongG: serializer.fromJson<double?>(json['maxLongG']),
      peakG: serializer.fromJson<double?>(json['peakG']),
      scoreVersion: serializer.fromJson<int?>(json['scoreVersion']),
      scorePace: serializer.fromJson<double?>(json['scorePace']),
      scoreConsistency: serializer.fromJson<double?>(json['scoreConsistency']),
      scoreControl: serializer.fromJson<double?>(json['scoreControl']),
      scoreExecution: serializer.fromJson<double?>(json['scoreExecution']),
      controlGripScore: serializer.fromJson<double?>(json['controlGripScore']),
      controlSmoothScore: serializer.fromJson<double?>(
        json['controlSmoothScore'],
      ),
      scoreImprovement: serializer.fromJson<double?>(json['scoreImprovement']),
      scoreOverall: serializer.fromJson<double?>(json['scoreOverall']),
      scoreConfidence: serializer.fromJson<double?>(json['scoreConfidence']),
      scoreReasons: serializer.fromJson<String?>(json['scoreReasons']),
      paceReferenceMs: serializer.fromJson<int?>(json['paceReferenceMs']),
      paceReferenceSource: serializer.fromJson<String?>(
        json['paceReferenceSource'],
      ),
      theoreticalBestMs: serializer.fromJson<int?>(json['theoreticalBestMs']),
      cleanLapCount: serializer.fromJson<int?>(json['cleanLapCount']),
      segmentCount: serializer.fromJson<int?>(json['segmentCount']),
      segmentSource: serializer.fromJson<String?>(json['segmentSource']),
      cornerCount: serializer.fromJson<int?>(json['cornerCount']),
      traceChannels: serializer.fromJson<String?>(json['traceChannels']),
      computedAt: serializer.fromJson<DateTime?>(json['computedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String?>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'detailed': serializer.toJson<bool>(detailed),
      'bestLapMs': serializer.toJson<int?>(bestLapMs),
      'avgLapMs': serializer.toJson<int?>(avgLapMs),
      'lapCount': serializer.toJson<int?>(lapCount),
      'totalTimeMs': serializer.toJson<int?>(totalTimeMs),
      'topSpeedMph': serializer.toJson<double?>(topSpeedMph),
      'topAccelG': serializer.toJson<double?>(topAccelG),
      'totalDistanceM': serializer.toJson<double?>(totalDistanceM),
      'durationMs': serializer.toJson<int?>(durationMs),
      'avgSpeedMph': serializer.toJson<double?>(avgSpeedMph),
      'maxLatG': serializer.toJson<double?>(maxLatG),
      'maxLongG': serializer.toJson<double?>(maxLongG),
      'peakG': serializer.toJson<double?>(peakG),
      'scoreVersion': serializer.toJson<int?>(scoreVersion),
      'scorePace': serializer.toJson<double?>(scorePace),
      'scoreConsistency': serializer.toJson<double?>(scoreConsistency),
      'scoreControl': serializer.toJson<double?>(scoreControl),
      'scoreExecution': serializer.toJson<double?>(scoreExecution),
      'controlGripScore': serializer.toJson<double?>(controlGripScore),
      'controlSmoothScore': serializer.toJson<double?>(controlSmoothScore),
      'scoreImprovement': serializer.toJson<double?>(scoreImprovement),
      'scoreOverall': serializer.toJson<double?>(scoreOverall),
      'scoreConfidence': serializer.toJson<double?>(scoreConfidence),
      'scoreReasons': serializer.toJson<String?>(scoreReasons),
      'paceReferenceMs': serializer.toJson<int?>(paceReferenceMs),
      'paceReferenceSource': serializer.toJson<String?>(paceReferenceSource),
      'theoreticalBestMs': serializer.toJson<int?>(theoreticalBestMs),
      'cleanLapCount': serializer.toJson<int?>(cleanLapCount),
      'segmentCount': serializer.toJson<int?>(segmentCount),
      'segmentSource': serializer.toJson<String?>(segmentSource),
      'cornerCount': serializer.toJson<int?>(cornerCount),
      'traceChannels': serializer.toJson<String?>(traceChannels),
      'computedAt': serializer.toJson<DateTime?>(computedAt),
    };
  }

  SessionSummaryRow copyWith({
    Value<String?> id = const Value.absent(),
    String? sessionId,
    bool? detailed,
    Value<int?> bestLapMs = const Value.absent(),
    Value<int?> avgLapMs = const Value.absent(),
    Value<int?> lapCount = const Value.absent(),
    Value<int?> totalTimeMs = const Value.absent(),
    Value<double?> topSpeedMph = const Value.absent(),
    Value<double?> topAccelG = const Value.absent(),
    Value<double?> totalDistanceM = const Value.absent(),
    Value<int?> durationMs = const Value.absent(),
    Value<double?> avgSpeedMph = const Value.absent(),
    Value<double?> maxLatG = const Value.absent(),
    Value<double?> maxLongG = const Value.absent(),
    Value<double?> peakG = const Value.absent(),
    Value<int?> scoreVersion = const Value.absent(),
    Value<double?> scorePace = const Value.absent(),
    Value<double?> scoreConsistency = const Value.absent(),
    Value<double?> scoreControl = const Value.absent(),
    Value<double?> scoreExecution = const Value.absent(),
    Value<double?> controlGripScore = const Value.absent(),
    Value<double?> controlSmoothScore = const Value.absent(),
    Value<double?> scoreImprovement = const Value.absent(),
    Value<double?> scoreOverall = const Value.absent(),
    Value<double?> scoreConfidence = const Value.absent(),
    Value<String?> scoreReasons = const Value.absent(),
    Value<int?> paceReferenceMs = const Value.absent(),
    Value<String?> paceReferenceSource = const Value.absent(),
    Value<int?> theoreticalBestMs = const Value.absent(),
    Value<int?> cleanLapCount = const Value.absent(),
    Value<int?> segmentCount = const Value.absent(),
    Value<String?> segmentSource = const Value.absent(),
    Value<int?> cornerCount = const Value.absent(),
    Value<String?> traceChannels = const Value.absent(),
    Value<DateTime?> computedAt = const Value.absent(),
  }) => SessionSummaryRow(
    id: id.present ? id.value : this.id,
    sessionId: sessionId ?? this.sessionId,
    detailed: detailed ?? this.detailed,
    bestLapMs: bestLapMs.present ? bestLapMs.value : this.bestLapMs,
    avgLapMs: avgLapMs.present ? avgLapMs.value : this.avgLapMs,
    lapCount: lapCount.present ? lapCount.value : this.lapCount,
    totalTimeMs: totalTimeMs.present ? totalTimeMs.value : this.totalTimeMs,
    topSpeedMph: topSpeedMph.present ? topSpeedMph.value : this.topSpeedMph,
    topAccelG: topAccelG.present ? topAccelG.value : this.topAccelG,
    totalDistanceM: totalDistanceM.present
        ? totalDistanceM.value
        : this.totalDistanceM,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    avgSpeedMph: avgSpeedMph.present ? avgSpeedMph.value : this.avgSpeedMph,
    maxLatG: maxLatG.present ? maxLatG.value : this.maxLatG,
    maxLongG: maxLongG.present ? maxLongG.value : this.maxLongG,
    peakG: peakG.present ? peakG.value : this.peakG,
    scoreVersion: scoreVersion.present ? scoreVersion.value : this.scoreVersion,
    scorePace: scorePace.present ? scorePace.value : this.scorePace,
    scoreConsistency: scoreConsistency.present
        ? scoreConsistency.value
        : this.scoreConsistency,
    scoreControl: scoreControl.present ? scoreControl.value : this.scoreControl,
    scoreExecution: scoreExecution.present
        ? scoreExecution.value
        : this.scoreExecution,
    controlGripScore: controlGripScore.present
        ? controlGripScore.value
        : this.controlGripScore,
    controlSmoothScore: controlSmoothScore.present
        ? controlSmoothScore.value
        : this.controlSmoothScore,
    scoreImprovement: scoreImprovement.present
        ? scoreImprovement.value
        : this.scoreImprovement,
    scoreOverall: scoreOverall.present ? scoreOverall.value : this.scoreOverall,
    scoreConfidence: scoreConfidence.present
        ? scoreConfidence.value
        : this.scoreConfidence,
    scoreReasons: scoreReasons.present ? scoreReasons.value : this.scoreReasons,
    paceReferenceMs: paceReferenceMs.present
        ? paceReferenceMs.value
        : this.paceReferenceMs,
    paceReferenceSource: paceReferenceSource.present
        ? paceReferenceSource.value
        : this.paceReferenceSource,
    theoreticalBestMs: theoreticalBestMs.present
        ? theoreticalBestMs.value
        : this.theoreticalBestMs,
    cleanLapCount: cleanLapCount.present
        ? cleanLapCount.value
        : this.cleanLapCount,
    segmentCount: segmentCount.present ? segmentCount.value : this.segmentCount,
    segmentSource: segmentSource.present
        ? segmentSource.value
        : this.segmentSource,
    cornerCount: cornerCount.present ? cornerCount.value : this.cornerCount,
    traceChannels: traceChannels.present
        ? traceChannels.value
        : this.traceChannels,
    computedAt: computedAt.present ? computedAt.value : this.computedAt,
  );
  SessionSummaryRow copyWithCompanion(SessionSummaryRowsCompanion data) {
    return SessionSummaryRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      detailed: data.detailed.present ? data.detailed.value : this.detailed,
      bestLapMs: data.bestLapMs.present ? data.bestLapMs.value : this.bestLapMs,
      avgLapMs: data.avgLapMs.present ? data.avgLapMs.value : this.avgLapMs,
      lapCount: data.lapCount.present ? data.lapCount.value : this.lapCount,
      totalTimeMs: data.totalTimeMs.present
          ? data.totalTimeMs.value
          : this.totalTimeMs,
      topSpeedMph: data.topSpeedMph.present
          ? data.topSpeedMph.value
          : this.topSpeedMph,
      topAccelG: data.topAccelG.present ? data.topAccelG.value : this.topAccelG,
      totalDistanceM: data.totalDistanceM.present
          ? data.totalDistanceM.value
          : this.totalDistanceM,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      avgSpeedMph: data.avgSpeedMph.present
          ? data.avgSpeedMph.value
          : this.avgSpeedMph,
      maxLatG: data.maxLatG.present ? data.maxLatG.value : this.maxLatG,
      maxLongG: data.maxLongG.present ? data.maxLongG.value : this.maxLongG,
      peakG: data.peakG.present ? data.peakG.value : this.peakG,
      scoreVersion: data.scoreVersion.present
          ? data.scoreVersion.value
          : this.scoreVersion,
      scorePace: data.scorePace.present ? data.scorePace.value : this.scorePace,
      scoreConsistency: data.scoreConsistency.present
          ? data.scoreConsistency.value
          : this.scoreConsistency,
      scoreControl: data.scoreControl.present
          ? data.scoreControl.value
          : this.scoreControl,
      scoreExecution: data.scoreExecution.present
          ? data.scoreExecution.value
          : this.scoreExecution,
      controlGripScore: data.controlGripScore.present
          ? data.controlGripScore.value
          : this.controlGripScore,
      controlSmoothScore: data.controlSmoothScore.present
          ? data.controlSmoothScore.value
          : this.controlSmoothScore,
      scoreImprovement: data.scoreImprovement.present
          ? data.scoreImprovement.value
          : this.scoreImprovement,
      scoreOverall: data.scoreOverall.present
          ? data.scoreOverall.value
          : this.scoreOverall,
      scoreConfidence: data.scoreConfidence.present
          ? data.scoreConfidence.value
          : this.scoreConfidence,
      scoreReasons: data.scoreReasons.present
          ? data.scoreReasons.value
          : this.scoreReasons,
      paceReferenceMs: data.paceReferenceMs.present
          ? data.paceReferenceMs.value
          : this.paceReferenceMs,
      paceReferenceSource: data.paceReferenceSource.present
          ? data.paceReferenceSource.value
          : this.paceReferenceSource,
      theoreticalBestMs: data.theoreticalBestMs.present
          ? data.theoreticalBestMs.value
          : this.theoreticalBestMs,
      cleanLapCount: data.cleanLapCount.present
          ? data.cleanLapCount.value
          : this.cleanLapCount,
      segmentCount: data.segmentCount.present
          ? data.segmentCount.value
          : this.segmentCount,
      segmentSource: data.segmentSource.present
          ? data.segmentSource.value
          : this.segmentSource,
      cornerCount: data.cornerCount.present
          ? data.cornerCount.value
          : this.cornerCount,
      traceChannels: data.traceChannels.present
          ? data.traceChannels.value
          : this.traceChannels,
      computedAt: data.computedAt.present
          ? data.computedAt.value
          : this.computedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionSummaryRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('detailed: $detailed, ')
          ..write('bestLapMs: $bestLapMs, ')
          ..write('avgLapMs: $avgLapMs, ')
          ..write('lapCount: $lapCount, ')
          ..write('totalTimeMs: $totalTimeMs, ')
          ..write('topSpeedMph: $topSpeedMph, ')
          ..write('topAccelG: $topAccelG, ')
          ..write('totalDistanceM: $totalDistanceM, ')
          ..write('durationMs: $durationMs, ')
          ..write('avgSpeedMph: $avgSpeedMph, ')
          ..write('maxLatG: $maxLatG, ')
          ..write('maxLongG: $maxLongG, ')
          ..write('peakG: $peakG, ')
          ..write('scoreVersion: $scoreVersion, ')
          ..write('scorePace: $scorePace, ')
          ..write('scoreConsistency: $scoreConsistency, ')
          ..write('scoreControl: $scoreControl, ')
          ..write('scoreExecution: $scoreExecution, ')
          ..write('controlGripScore: $controlGripScore, ')
          ..write('controlSmoothScore: $controlSmoothScore, ')
          ..write('scoreImprovement: $scoreImprovement, ')
          ..write('scoreOverall: $scoreOverall, ')
          ..write('scoreConfidence: $scoreConfidence, ')
          ..write('scoreReasons: $scoreReasons, ')
          ..write('paceReferenceMs: $paceReferenceMs, ')
          ..write('paceReferenceSource: $paceReferenceSource, ')
          ..write('theoreticalBestMs: $theoreticalBestMs, ')
          ..write('cleanLapCount: $cleanLapCount, ')
          ..write('segmentCount: $segmentCount, ')
          ..write('segmentSource: $segmentSource, ')
          ..write('cornerCount: $cornerCount, ')
          ..write('traceChannels: $traceChannels, ')
          ..write('computedAt: $computedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    sessionId,
    detailed,
    bestLapMs,
    avgLapMs,
    lapCount,
    totalTimeMs,
    topSpeedMph,
    topAccelG,
    totalDistanceM,
    durationMs,
    avgSpeedMph,
    maxLatG,
    maxLongG,
    peakG,
    scoreVersion,
    scorePace,
    scoreConsistency,
    scoreControl,
    scoreExecution,
    controlGripScore,
    controlSmoothScore,
    scoreImprovement,
    scoreOverall,
    scoreConfidence,
    scoreReasons,
    paceReferenceMs,
    paceReferenceSource,
    theoreticalBestMs,
    cleanLapCount,
    segmentCount,
    segmentSource,
    cornerCount,
    traceChannels,
    computedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionSummaryRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.detailed == this.detailed &&
          other.bestLapMs == this.bestLapMs &&
          other.avgLapMs == this.avgLapMs &&
          other.lapCount == this.lapCount &&
          other.totalTimeMs == this.totalTimeMs &&
          other.topSpeedMph == this.topSpeedMph &&
          other.topAccelG == this.topAccelG &&
          other.totalDistanceM == this.totalDistanceM &&
          other.durationMs == this.durationMs &&
          other.avgSpeedMph == this.avgSpeedMph &&
          other.maxLatG == this.maxLatG &&
          other.maxLongG == this.maxLongG &&
          other.peakG == this.peakG &&
          other.scoreVersion == this.scoreVersion &&
          other.scorePace == this.scorePace &&
          other.scoreConsistency == this.scoreConsistency &&
          other.scoreControl == this.scoreControl &&
          other.scoreExecution == this.scoreExecution &&
          other.controlGripScore == this.controlGripScore &&
          other.controlSmoothScore == this.controlSmoothScore &&
          other.scoreImprovement == this.scoreImprovement &&
          other.scoreOverall == this.scoreOverall &&
          other.scoreConfidence == this.scoreConfidence &&
          other.scoreReasons == this.scoreReasons &&
          other.paceReferenceMs == this.paceReferenceMs &&
          other.paceReferenceSource == this.paceReferenceSource &&
          other.theoreticalBestMs == this.theoreticalBestMs &&
          other.cleanLapCount == this.cleanLapCount &&
          other.segmentCount == this.segmentCount &&
          other.segmentSource == this.segmentSource &&
          other.cornerCount == this.cornerCount &&
          other.traceChannels == this.traceChannels &&
          other.computedAt == this.computedAt);
}

class SessionSummaryRowsCompanion extends UpdateCompanion<SessionSummaryRow> {
  final Value<String?> id;
  final Value<String> sessionId;
  final Value<bool> detailed;
  final Value<int?> bestLapMs;
  final Value<int?> avgLapMs;
  final Value<int?> lapCount;
  final Value<int?> totalTimeMs;
  final Value<double?> topSpeedMph;
  final Value<double?> topAccelG;
  final Value<double?> totalDistanceM;
  final Value<int?> durationMs;
  final Value<double?> avgSpeedMph;
  final Value<double?> maxLatG;
  final Value<double?> maxLongG;
  final Value<double?> peakG;
  final Value<int?> scoreVersion;
  final Value<double?> scorePace;
  final Value<double?> scoreConsistency;
  final Value<double?> scoreControl;
  final Value<double?> scoreExecution;
  final Value<double?> controlGripScore;
  final Value<double?> controlSmoothScore;
  final Value<double?> scoreImprovement;
  final Value<double?> scoreOverall;
  final Value<double?> scoreConfidence;
  final Value<String?> scoreReasons;
  final Value<int?> paceReferenceMs;
  final Value<String?> paceReferenceSource;
  final Value<int?> theoreticalBestMs;
  final Value<int?> cleanLapCount;
  final Value<int?> segmentCount;
  final Value<String?> segmentSource;
  final Value<int?> cornerCount;
  final Value<String?> traceChannels;
  final Value<DateTime?> computedAt;
  final Value<int> rowid;
  const SessionSummaryRowsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.detailed = const Value.absent(),
    this.bestLapMs = const Value.absent(),
    this.avgLapMs = const Value.absent(),
    this.lapCount = const Value.absent(),
    this.totalTimeMs = const Value.absent(),
    this.topSpeedMph = const Value.absent(),
    this.topAccelG = const Value.absent(),
    this.totalDistanceM = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.avgSpeedMph = const Value.absent(),
    this.maxLatG = const Value.absent(),
    this.maxLongG = const Value.absent(),
    this.peakG = const Value.absent(),
    this.scoreVersion = const Value.absent(),
    this.scorePace = const Value.absent(),
    this.scoreConsistency = const Value.absent(),
    this.scoreControl = const Value.absent(),
    this.scoreExecution = const Value.absent(),
    this.controlGripScore = const Value.absent(),
    this.controlSmoothScore = const Value.absent(),
    this.scoreImprovement = const Value.absent(),
    this.scoreOverall = const Value.absent(),
    this.scoreConfidence = const Value.absent(),
    this.scoreReasons = const Value.absent(),
    this.paceReferenceMs = const Value.absent(),
    this.paceReferenceSource = const Value.absent(),
    this.theoreticalBestMs = const Value.absent(),
    this.cleanLapCount = const Value.absent(),
    this.segmentCount = const Value.absent(),
    this.segmentSource = const Value.absent(),
    this.cornerCount = const Value.absent(),
    this.traceChannels = const Value.absent(),
    this.computedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionSummaryRowsCompanion.insert({
    this.id = const Value.absent(),
    required String sessionId,
    this.detailed = const Value.absent(),
    this.bestLapMs = const Value.absent(),
    this.avgLapMs = const Value.absent(),
    this.lapCount = const Value.absent(),
    this.totalTimeMs = const Value.absent(),
    this.topSpeedMph = const Value.absent(),
    this.topAccelG = const Value.absent(),
    this.totalDistanceM = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.avgSpeedMph = const Value.absent(),
    this.maxLatG = const Value.absent(),
    this.maxLongG = const Value.absent(),
    this.peakG = const Value.absent(),
    this.scoreVersion = const Value.absent(),
    this.scorePace = const Value.absent(),
    this.scoreConsistency = const Value.absent(),
    this.scoreControl = const Value.absent(),
    this.scoreExecution = const Value.absent(),
    this.controlGripScore = const Value.absent(),
    this.controlSmoothScore = const Value.absent(),
    this.scoreImprovement = const Value.absent(),
    this.scoreOverall = const Value.absent(),
    this.scoreConfidence = const Value.absent(),
    this.scoreReasons = const Value.absent(),
    this.paceReferenceMs = const Value.absent(),
    this.paceReferenceSource = const Value.absent(),
    this.theoreticalBestMs = const Value.absent(),
    this.cleanLapCount = const Value.absent(),
    this.segmentCount = const Value.absent(),
    this.segmentSource = const Value.absent(),
    this.cornerCount = const Value.absent(),
    this.traceChannels = const Value.absent(),
    this.computedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId);
  static Insertable<SessionSummaryRow> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<bool>? detailed,
    Expression<int>? bestLapMs,
    Expression<int>? avgLapMs,
    Expression<int>? lapCount,
    Expression<int>? totalTimeMs,
    Expression<double>? topSpeedMph,
    Expression<double>? topAccelG,
    Expression<double>? totalDistanceM,
    Expression<int>? durationMs,
    Expression<double>? avgSpeedMph,
    Expression<double>? maxLatG,
    Expression<double>? maxLongG,
    Expression<double>? peakG,
    Expression<int>? scoreVersion,
    Expression<double>? scorePace,
    Expression<double>? scoreConsistency,
    Expression<double>? scoreControl,
    Expression<double>? scoreExecution,
    Expression<double>? controlGripScore,
    Expression<double>? controlSmoothScore,
    Expression<double>? scoreImprovement,
    Expression<double>? scoreOverall,
    Expression<double>? scoreConfidence,
    Expression<String>? scoreReasons,
    Expression<int>? paceReferenceMs,
    Expression<String>? paceReferenceSource,
    Expression<int>? theoreticalBestMs,
    Expression<int>? cleanLapCount,
    Expression<int>? segmentCount,
    Expression<String>? segmentSource,
    Expression<int>? cornerCount,
    Expression<String>? traceChannels,
    Expression<DateTime>? computedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (detailed != null) 'detailed': detailed,
      if (bestLapMs != null) 'best_lap_ms': bestLapMs,
      if (avgLapMs != null) 'avg_lap_ms': avgLapMs,
      if (lapCount != null) 'lap_count': lapCount,
      if (totalTimeMs != null) 'total_time_ms': totalTimeMs,
      if (topSpeedMph != null) 'top_speed_mph': topSpeedMph,
      if (topAccelG != null) 'top_accel_g': topAccelG,
      if (totalDistanceM != null) 'total_distance_m': totalDistanceM,
      if (durationMs != null) 'duration_ms': durationMs,
      if (avgSpeedMph != null) 'avg_speed_mph': avgSpeedMph,
      if (maxLatG != null) 'max_lat_g': maxLatG,
      if (maxLongG != null) 'max_long_g': maxLongG,
      if (peakG != null) 'peak_g': peakG,
      if (scoreVersion != null) 'score_version': scoreVersion,
      if (scorePace != null) 'score_pace': scorePace,
      if (scoreConsistency != null) 'score_consistency': scoreConsistency,
      if (scoreControl != null) 'score_control': scoreControl,
      if (scoreExecution != null) 'score_execution': scoreExecution,
      if (controlGripScore != null) 'control_grip_score': controlGripScore,
      if (controlSmoothScore != null)
        'control_smooth_score': controlSmoothScore,
      if (scoreImprovement != null) 'score_improvement': scoreImprovement,
      if (scoreOverall != null) 'score_overall': scoreOverall,
      if (scoreConfidence != null) 'score_confidence': scoreConfidence,
      if (scoreReasons != null) 'score_reasons': scoreReasons,
      if (paceReferenceMs != null) 'pace_reference_ms': paceReferenceMs,
      if (paceReferenceSource != null)
        'pace_reference_source': paceReferenceSource,
      if (theoreticalBestMs != null) 'theoretical_best_ms': theoreticalBestMs,
      if (cleanLapCount != null) 'clean_lap_count': cleanLapCount,
      if (segmentCount != null) 'segment_count': segmentCount,
      if (segmentSource != null) 'segment_source': segmentSource,
      if (cornerCount != null) 'corner_count': cornerCount,
      if (traceChannels != null) 'trace_channels': traceChannels,
      if (computedAt != null) 'computed_at': computedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionSummaryRowsCompanion copyWith({
    Value<String?>? id,
    Value<String>? sessionId,
    Value<bool>? detailed,
    Value<int?>? bestLapMs,
    Value<int?>? avgLapMs,
    Value<int?>? lapCount,
    Value<int?>? totalTimeMs,
    Value<double?>? topSpeedMph,
    Value<double?>? topAccelG,
    Value<double?>? totalDistanceM,
    Value<int?>? durationMs,
    Value<double?>? avgSpeedMph,
    Value<double?>? maxLatG,
    Value<double?>? maxLongG,
    Value<double?>? peakG,
    Value<int?>? scoreVersion,
    Value<double?>? scorePace,
    Value<double?>? scoreConsistency,
    Value<double?>? scoreControl,
    Value<double?>? scoreExecution,
    Value<double?>? controlGripScore,
    Value<double?>? controlSmoothScore,
    Value<double?>? scoreImprovement,
    Value<double?>? scoreOverall,
    Value<double?>? scoreConfidence,
    Value<String?>? scoreReasons,
    Value<int?>? paceReferenceMs,
    Value<String?>? paceReferenceSource,
    Value<int?>? theoreticalBestMs,
    Value<int?>? cleanLapCount,
    Value<int?>? segmentCount,
    Value<String?>? segmentSource,
    Value<int?>? cornerCount,
    Value<String?>? traceChannels,
    Value<DateTime?>? computedAt,
    Value<int>? rowid,
  }) {
    return SessionSummaryRowsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      detailed: detailed ?? this.detailed,
      bestLapMs: bestLapMs ?? this.bestLapMs,
      avgLapMs: avgLapMs ?? this.avgLapMs,
      lapCount: lapCount ?? this.lapCount,
      totalTimeMs: totalTimeMs ?? this.totalTimeMs,
      topSpeedMph: topSpeedMph ?? this.topSpeedMph,
      topAccelG: topAccelG ?? this.topAccelG,
      totalDistanceM: totalDistanceM ?? this.totalDistanceM,
      durationMs: durationMs ?? this.durationMs,
      avgSpeedMph: avgSpeedMph ?? this.avgSpeedMph,
      maxLatG: maxLatG ?? this.maxLatG,
      maxLongG: maxLongG ?? this.maxLongG,
      peakG: peakG ?? this.peakG,
      scoreVersion: scoreVersion ?? this.scoreVersion,
      scorePace: scorePace ?? this.scorePace,
      scoreConsistency: scoreConsistency ?? this.scoreConsistency,
      scoreControl: scoreControl ?? this.scoreControl,
      scoreExecution: scoreExecution ?? this.scoreExecution,
      controlGripScore: controlGripScore ?? this.controlGripScore,
      controlSmoothScore: controlSmoothScore ?? this.controlSmoothScore,
      scoreImprovement: scoreImprovement ?? this.scoreImprovement,
      scoreOverall: scoreOverall ?? this.scoreOverall,
      scoreConfidence: scoreConfidence ?? this.scoreConfidence,
      scoreReasons: scoreReasons ?? this.scoreReasons,
      paceReferenceMs: paceReferenceMs ?? this.paceReferenceMs,
      paceReferenceSource: paceReferenceSource ?? this.paceReferenceSource,
      theoreticalBestMs: theoreticalBestMs ?? this.theoreticalBestMs,
      cleanLapCount: cleanLapCount ?? this.cleanLapCount,
      segmentCount: segmentCount ?? this.segmentCount,
      segmentSource: segmentSource ?? this.segmentSource,
      cornerCount: cornerCount ?? this.cornerCount,
      traceChannels: traceChannels ?? this.traceChannels,
      computedAt: computedAt ?? this.computedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (detailed.present) {
      map['detailed'] = Variable<bool>(detailed.value);
    }
    if (bestLapMs.present) {
      map['best_lap_ms'] = Variable<int>(bestLapMs.value);
    }
    if (avgLapMs.present) {
      map['avg_lap_ms'] = Variable<int>(avgLapMs.value);
    }
    if (lapCount.present) {
      map['lap_count'] = Variable<int>(lapCount.value);
    }
    if (totalTimeMs.present) {
      map['total_time_ms'] = Variable<int>(totalTimeMs.value);
    }
    if (topSpeedMph.present) {
      map['top_speed_mph'] = Variable<double>(topSpeedMph.value);
    }
    if (topAccelG.present) {
      map['top_accel_g'] = Variable<double>(topAccelG.value);
    }
    if (totalDistanceM.present) {
      map['total_distance_m'] = Variable<double>(totalDistanceM.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (avgSpeedMph.present) {
      map['avg_speed_mph'] = Variable<double>(avgSpeedMph.value);
    }
    if (maxLatG.present) {
      map['max_lat_g'] = Variable<double>(maxLatG.value);
    }
    if (maxLongG.present) {
      map['max_long_g'] = Variable<double>(maxLongG.value);
    }
    if (peakG.present) {
      map['peak_g'] = Variable<double>(peakG.value);
    }
    if (scoreVersion.present) {
      map['score_version'] = Variable<int>(scoreVersion.value);
    }
    if (scorePace.present) {
      map['score_pace'] = Variable<double>(scorePace.value);
    }
    if (scoreConsistency.present) {
      map['score_consistency'] = Variable<double>(scoreConsistency.value);
    }
    if (scoreControl.present) {
      map['score_control'] = Variable<double>(scoreControl.value);
    }
    if (scoreExecution.present) {
      map['score_execution'] = Variable<double>(scoreExecution.value);
    }
    if (controlGripScore.present) {
      map['control_grip_score'] = Variable<double>(controlGripScore.value);
    }
    if (controlSmoothScore.present) {
      map['control_smooth_score'] = Variable<double>(controlSmoothScore.value);
    }
    if (scoreImprovement.present) {
      map['score_improvement'] = Variable<double>(scoreImprovement.value);
    }
    if (scoreOverall.present) {
      map['score_overall'] = Variable<double>(scoreOverall.value);
    }
    if (scoreConfidence.present) {
      map['score_confidence'] = Variable<double>(scoreConfidence.value);
    }
    if (scoreReasons.present) {
      map['score_reasons'] = Variable<String>(scoreReasons.value);
    }
    if (paceReferenceMs.present) {
      map['pace_reference_ms'] = Variable<int>(paceReferenceMs.value);
    }
    if (paceReferenceSource.present) {
      map['pace_reference_source'] = Variable<String>(
        paceReferenceSource.value,
      );
    }
    if (theoreticalBestMs.present) {
      map['theoretical_best_ms'] = Variable<int>(theoreticalBestMs.value);
    }
    if (cleanLapCount.present) {
      map['clean_lap_count'] = Variable<int>(cleanLapCount.value);
    }
    if (segmentCount.present) {
      map['segment_count'] = Variable<int>(segmentCount.value);
    }
    if (segmentSource.present) {
      map['segment_source'] = Variable<String>(segmentSource.value);
    }
    if (cornerCount.present) {
      map['corner_count'] = Variable<int>(cornerCount.value);
    }
    if (traceChannels.present) {
      map['trace_channels'] = Variable<String>(traceChannels.value);
    }
    if (computedAt.present) {
      map['computed_at'] = Variable<DateTime>(computedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionSummaryRowsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('detailed: $detailed, ')
          ..write('bestLapMs: $bestLapMs, ')
          ..write('avgLapMs: $avgLapMs, ')
          ..write('lapCount: $lapCount, ')
          ..write('totalTimeMs: $totalTimeMs, ')
          ..write('topSpeedMph: $topSpeedMph, ')
          ..write('topAccelG: $topAccelG, ')
          ..write('totalDistanceM: $totalDistanceM, ')
          ..write('durationMs: $durationMs, ')
          ..write('avgSpeedMph: $avgSpeedMph, ')
          ..write('maxLatG: $maxLatG, ')
          ..write('maxLongG: $maxLongG, ')
          ..write('peakG: $peakG, ')
          ..write('scoreVersion: $scoreVersion, ')
          ..write('scorePace: $scorePace, ')
          ..write('scoreConsistency: $scoreConsistency, ')
          ..write('scoreControl: $scoreControl, ')
          ..write('scoreExecution: $scoreExecution, ')
          ..write('controlGripScore: $controlGripScore, ')
          ..write('controlSmoothScore: $controlSmoothScore, ')
          ..write('scoreImprovement: $scoreImprovement, ')
          ..write('scoreOverall: $scoreOverall, ')
          ..write('scoreConfidence: $scoreConfidence, ')
          ..write('scoreReasons: $scoreReasons, ')
          ..write('paceReferenceMs: $paceReferenceMs, ')
          ..write('paceReferenceSource: $paceReferenceSource, ')
          ..write('theoreticalBestMs: $theoreticalBestMs, ')
          ..write('cleanLapCount: $cleanLapCount, ')
          ..write('segmentCount: $segmentCount, ')
          ..write('segmentSource: $segmentSource, ')
          ..write('cornerCount: $cornerCount, ')
          ..write('traceChannels: $traceChannels, ')
          ..write('computedAt: $computedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LapRowsTable extends LapRows with TableInfo<$LapRowsTable, LapRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LapRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES session_rows (id)',
    ),
  );
  static const VerificationMeta _lapNumberMeta = const VerificationMeta(
    'lapNumber',
  );
  @override
  late final GeneratedColumn<int> lapNumber = GeneratedColumn<int>(
    'lap_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qualityMeta = const VerificationMeta(
    'quality',
  );
  @override
  late final GeneratedColumn<String> quality = GeneratedColumn<String>(
    'quality',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _qualityReasonMeta = const VerificationMeta(
    'qualityReason',
  );
  @override
  late final GeneratedColumn<String> qualityReason = GeneratedColumn<String>(
    'quality_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> startedAt =
      GeneratedColumn<int>(
        'started_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($LapRowsTable.$converterstartedAtn);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> endedAt =
      GeneratedColumn<int>(
        'ended_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($LapRowsTable.$converterendedAtn);
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> createdAt =
      GeneratedColumn<int>(
        'created_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($LapRowsTable.$convertercreatedAtn);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    lapNumber,
    quality,
    qualityReason,
    startedAt,
    endedAt,
    durationMs,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lap_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<LapRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('lap_number')) {
      context.handle(
        _lapNumberMeta,
        lapNumber.isAcceptableOrUnknown(data['lap_number']!, _lapNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_lapNumberMeta);
    }
    if (data.containsKey('quality')) {
      context.handle(
        _qualityMeta,
        quality.isAcceptableOrUnknown(data['quality']!, _qualityMeta),
      );
    }
    if (data.containsKey('quality_reason')) {
      context.handle(
        _qualityReasonMeta,
        qualityReason.isAcceptableOrUnknown(
          data['quality_reason']!,
          _qualityReasonMeta,
        ),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LapRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LapRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      lapNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lap_number'],
      )!,
      quality: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quality'],
      ),
      qualityReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quality_reason'],
      ),
      startedAt: $LapRowsTable.$converterstartedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}started_at'],
        ),
      ),
      endedAt: $LapRowsTable.$converterendedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}ended_at'],
        ),
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      createdAt: $LapRowsTable.$convertercreatedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}created_at'],
        ),
      ),
    );
  }

  @override
  $LapRowsTable createAlias(String alias) {
    return $LapRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterstartedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime?, int?> $converterstartedAtn =
      NullAwareTypeConverter.wrap($converterstartedAt);
  static TypeConverter<DateTime, int> $converterendedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime?, int?> $converterendedAtn =
      NullAwareTypeConverter.wrap($converterendedAt);
  static TypeConverter<DateTime, int> $convertercreatedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime?, int?> $convertercreatedAtn =
      NullAwareTypeConverter.wrap($convertercreatedAt);
}

class LapRow extends DataClass implements Insertable<LapRow> {
  final String id;
  final String sessionId;
  final int lapNumber;

  /// The classifier's verdict — `clean` / `out` / `in` / `traffic` /
  /// `incident` / `invalid` / `unclassified` — denormalised like every other
  /// server-owned enum here. Nullable because this is a cache: a row synced
  /// before Perseus grew the column has none, and it reads back as
  /// `unclassified`, never as clean.
  final String? quality;

  /// The server's own sentence explaining that verdict. English, unlocalized,
  /// and shown as supporting detail rather than as primary copy.
  final String? qualityReason;
  final DateTime? startedAt;

  /// Null until the lap closes.
  final DateTime? endedAt;
  final int? durationMs;
  final DateTime? createdAt;
  const LapRow({
    required this.id,
    required this.sessionId,
    required this.lapNumber,
    this.quality,
    this.qualityReason,
    this.startedAt,
    this.endedAt,
    this.durationMs,
    this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['session_id'] = Variable<String>(sessionId);
    map['lap_number'] = Variable<int>(lapNumber);
    if (!nullToAbsent || quality != null) {
      map['quality'] = Variable<String>(quality);
    }
    if (!nullToAbsent || qualityReason != null) {
      map['quality_reason'] = Variable<String>(qualityReason);
    }
    if (!nullToAbsent || startedAt != null) {
      map['started_at'] = Variable<int>(
        $LapRowsTable.$converterstartedAtn.toSql(startedAt),
      );
    }
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<int>(
        $LapRowsTable.$converterendedAtn.toSql(endedAt),
      );
    }
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    if (!nullToAbsent || createdAt != null) {
      map['created_at'] = Variable<int>(
        $LapRowsTable.$convertercreatedAtn.toSql(createdAt),
      );
    }
    return map;
  }

  LapRowsCompanion toCompanion(bool nullToAbsent) {
    return LapRowsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      lapNumber: Value(lapNumber),
      quality: quality == null && nullToAbsent
          ? const Value.absent()
          : Value(quality),
      qualityReason: qualityReason == null && nullToAbsent
          ? const Value.absent()
          : Value(qualityReason),
      startedAt: startedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      createdAt: createdAt == null && nullToAbsent
          ? const Value.absent()
          : Value(createdAt),
    );
  }

  factory LapRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LapRow(
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      lapNumber: serializer.fromJson<int>(json['lapNumber']),
      quality: serializer.fromJson<String?>(json['quality']),
      qualityReason: serializer.fromJson<String?>(json['qualityReason']),
      startedAt: serializer.fromJson<DateTime?>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      createdAt: serializer.fromJson<DateTime?>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'lapNumber': serializer.toJson<int>(lapNumber),
      'quality': serializer.toJson<String?>(quality),
      'qualityReason': serializer.toJson<String?>(qualityReason),
      'startedAt': serializer.toJson<DateTime?>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'durationMs': serializer.toJson<int?>(durationMs),
      'createdAt': serializer.toJson<DateTime?>(createdAt),
    };
  }

  LapRow copyWith({
    String? id,
    String? sessionId,
    int? lapNumber,
    Value<String?> quality = const Value.absent(),
    Value<String?> qualityReason = const Value.absent(),
    Value<DateTime?> startedAt = const Value.absent(),
    Value<DateTime?> endedAt = const Value.absent(),
    Value<int?> durationMs = const Value.absent(),
    Value<DateTime?> createdAt = const Value.absent(),
  }) => LapRow(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    lapNumber: lapNumber ?? this.lapNumber,
    quality: quality.present ? quality.value : this.quality,
    qualityReason: qualityReason.present
        ? qualityReason.value
        : this.qualityReason,
    startedAt: startedAt.present ? startedAt.value : this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    createdAt: createdAt.present ? createdAt.value : this.createdAt,
  );
  LapRow copyWithCompanion(LapRowsCompanion data) {
    return LapRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      lapNumber: data.lapNumber.present ? data.lapNumber.value : this.lapNumber,
      quality: data.quality.present ? data.quality.value : this.quality,
      qualityReason: data.qualityReason.present
          ? data.qualityReason.value
          : this.qualityReason,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LapRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('lapNumber: $lapNumber, ')
          ..write('quality: $quality, ')
          ..write('qualityReason: $qualityReason, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    lapNumber,
    quality,
    qualityReason,
    startedAt,
    endedAt,
    durationMs,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LapRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.lapNumber == this.lapNumber &&
          other.quality == this.quality &&
          other.qualityReason == this.qualityReason &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.durationMs == this.durationMs &&
          other.createdAt == this.createdAt);
}

class LapRowsCompanion extends UpdateCompanion<LapRow> {
  final Value<String> id;
  final Value<String> sessionId;
  final Value<int> lapNumber;
  final Value<String?> quality;
  final Value<String?> qualityReason;
  final Value<DateTime?> startedAt;
  final Value<DateTime?> endedAt;
  final Value<int?> durationMs;
  final Value<DateTime?> createdAt;
  final Value<int> rowid;
  const LapRowsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.lapNumber = const Value.absent(),
    this.quality = const Value.absent(),
    this.qualityReason = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LapRowsCompanion.insert({
    required String id,
    required String sessionId,
    required int lapNumber,
    this.quality = const Value.absent(),
    this.qualityReason = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sessionId = Value(sessionId),
       lapNumber = Value(lapNumber);
  static Insertable<LapRow> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<int>? lapNumber,
    Expression<String>? quality,
    Expression<String>? qualityReason,
    Expression<int>? startedAt,
    Expression<int>? endedAt,
    Expression<int>? durationMs,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (lapNumber != null) 'lap_number': lapNumber,
      if (quality != null) 'quality': quality,
      if (qualityReason != null) 'quality_reason': qualityReason,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LapRowsCompanion copyWith({
    Value<String>? id,
    Value<String>? sessionId,
    Value<int>? lapNumber,
    Value<String?>? quality,
    Value<String?>? qualityReason,
    Value<DateTime?>? startedAt,
    Value<DateTime?>? endedAt,
    Value<int?>? durationMs,
    Value<DateTime?>? createdAt,
    Value<int>? rowid,
  }) {
    return LapRowsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      lapNumber: lapNumber ?? this.lapNumber,
      quality: quality ?? this.quality,
      qualityReason: qualityReason ?? this.qualityReason,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      durationMs: durationMs ?? this.durationMs,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (lapNumber.present) {
      map['lap_number'] = Variable<int>(lapNumber.value);
    }
    if (quality.present) {
      map['quality'] = Variable<String>(quality.value);
    }
    if (qualityReason.present) {
      map['quality_reason'] = Variable<String>(qualityReason.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<int>(
        $LapRowsTable.$converterstartedAtn.toSql(startedAt.value),
      );
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<int>(
        $LapRowsTable.$converterendedAtn.toSql(endedAt.value),
      );
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
        $LapRowsTable.$convertercreatedAtn.toSql(createdAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LapRowsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('lapNumber: $lapNumber, ')
          ..write('quality: $quality, ')
          ..write('qualityReason: $qualityReason, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SampleRowsTable extends SampleRows
    with TableInfo<$SampleRowsTable, SampleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SampleRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES session_rows (id)',
    ),
  );
  static const VerificationMeta _lapIdMeta = const VerificationMeta('lapId');
  @override
  late final GeneratedColumn<String> lapId = GeneratedColumn<String>(
    'lap_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lapNumberMeta = const VerificationMeta(
    'lapNumber',
  );
  @override
  late final GeneratedColumn<int> lapNumber = GeneratedColumn<int>(
    'lap_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _elapsedSMeta = const VerificationMeta(
    'elapsedS',
  );
  @override
  late final GeneratedColumn<double> elapsedS = GeneratedColumn<double>(
    'elapsed_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gpsUpdateMeta = const VerificationMeta(
    'gpsUpdate',
  );
  @override
  late final GeneratedColumn<bool> gpsUpdate = GeneratedColumn<bool>(
    'gps_update',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("gps_update" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _gpsDelaySecondsMeta = const VerificationMeta(
    'gpsDelaySeconds',
  );
  @override
  late final GeneratedColumn<double> gpsDelaySeconds = GeneratedColumn<double>(
    'gps_delay_seconds',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _accuracyMMeta = const VerificationMeta(
    'accuracyM',
  );
  @override
  late final GeneratedColumn<double> accuracyM = GeneratedColumn<double>(
    'accuracy_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lngMeta = const VerificationMeta('lng');
  @override
  late final GeneratedColumn<double> lng = GeneratedColumn<double>(
    'lng',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _altitudeMMeta = const VerificationMeta(
    'altitudeM',
  );
  @override
  late final GeneratedColumn<double> altitudeM = GeneratedColumn<double>(
    'altitude_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _speedMphMeta = const VerificationMeta(
    'speedMph',
  );
  @override
  late final GeneratedColumn<double> speedMph = GeneratedColumn<double>(
    'speed_mph',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _headingMeta = const VerificationMeta(
    'heading',
  );
  @override
  late final GeneratedColumn<double> heading = GeneratedColumn<double>(
    'heading',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _accelXMeta = const VerificationMeta('accelX');
  @override
  late final GeneratedColumn<double> accelX = GeneratedColumn<double>(
    'accel_x',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _accelYMeta = const VerificationMeta('accelY');
  @override
  late final GeneratedColumn<double> accelY = GeneratedColumn<double>(
    'accel_y',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _accelZMeta = const VerificationMeta('accelZ');
  @override
  late final GeneratedColumn<double> accelZ = GeneratedColumn<double>(
    'accel_z',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _obdUpdateMeta = const VerificationMeta(
    'obdUpdate',
  );
  @override
  late final GeneratedColumn<bool> obdUpdate = GeneratedColumn<bool>(
    'obd_update',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("obd_update" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _obdMeta = const VerificationMeta('obd');
  @override
  late final GeneratedColumn<String> obd = GeneratedColumn<String>(
    'obd',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> recordedAt =
      GeneratedColumn<int>(
        'recorded_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($SampleRowsTable.$converterrecordedAtn);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    lapId,
    lapNumber,
    elapsedS,
    gpsUpdate,
    gpsDelaySeconds,
    accuracyM,
    lat,
    lng,
    altitudeM,
    speedMph,
    heading,
    accelX,
    accelY,
    accelZ,
    obdUpdate,
    obd,
    recordedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sample_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<SampleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('lap_id')) {
      context.handle(
        _lapIdMeta,
        lapId.isAcceptableOrUnknown(data['lap_id']!, _lapIdMeta),
      );
    }
    if (data.containsKey('lap_number')) {
      context.handle(
        _lapNumberMeta,
        lapNumber.isAcceptableOrUnknown(data['lap_number']!, _lapNumberMeta),
      );
    }
    if (data.containsKey('elapsed_s')) {
      context.handle(
        _elapsedSMeta,
        elapsedS.isAcceptableOrUnknown(data['elapsed_s']!, _elapsedSMeta),
      );
    } else if (isInserting) {
      context.missing(_elapsedSMeta);
    }
    if (data.containsKey('gps_update')) {
      context.handle(
        _gpsUpdateMeta,
        gpsUpdate.isAcceptableOrUnknown(data['gps_update']!, _gpsUpdateMeta),
      );
    }
    if (data.containsKey('gps_delay_seconds')) {
      context.handle(
        _gpsDelaySecondsMeta,
        gpsDelaySeconds.isAcceptableOrUnknown(
          data['gps_delay_seconds']!,
          _gpsDelaySecondsMeta,
        ),
      );
    }
    if (data.containsKey('accuracy_m')) {
      context.handle(
        _accuracyMMeta,
        accuracyM.isAcceptableOrUnknown(data['accuracy_m']!, _accuracyMMeta),
      );
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lng')) {
      context.handle(
        _lngMeta,
        lng.isAcceptableOrUnknown(data['lng']!, _lngMeta),
      );
    } else if (isInserting) {
      context.missing(_lngMeta);
    }
    if (data.containsKey('altitude_m')) {
      context.handle(
        _altitudeMMeta,
        altitudeM.isAcceptableOrUnknown(data['altitude_m']!, _altitudeMMeta),
      );
    }
    if (data.containsKey('speed_mph')) {
      context.handle(
        _speedMphMeta,
        speedMph.isAcceptableOrUnknown(data['speed_mph']!, _speedMphMeta),
      );
    }
    if (data.containsKey('heading')) {
      context.handle(
        _headingMeta,
        heading.isAcceptableOrUnknown(data['heading']!, _headingMeta),
      );
    }
    if (data.containsKey('accel_x')) {
      context.handle(
        _accelXMeta,
        accelX.isAcceptableOrUnknown(data['accel_x']!, _accelXMeta),
      );
    }
    if (data.containsKey('accel_y')) {
      context.handle(
        _accelYMeta,
        accelY.isAcceptableOrUnknown(data['accel_y']!, _accelYMeta),
      );
    }
    if (data.containsKey('accel_z')) {
      context.handle(
        _accelZMeta,
        accelZ.isAcceptableOrUnknown(data['accel_z']!, _accelZMeta),
      );
    }
    if (data.containsKey('obd_update')) {
      context.handle(
        _obdUpdateMeta,
        obdUpdate.isAcceptableOrUnknown(data['obd_update']!, _obdUpdateMeta),
      );
    }
    if (data.containsKey('obd')) {
      context.handle(
        _obdMeta,
        obd.isAcceptableOrUnknown(data['obd']!, _obdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SampleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SampleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      lapId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lap_id'],
      ),
      lapNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lap_number'],
      ),
      elapsedS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}elapsed_s'],
      )!,
      gpsUpdate: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}gps_update'],
      )!,
      gpsDelaySeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}gps_delay_seconds'],
      )!,
      accuracyM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy_m'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      lng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lng'],
      )!,
      altitudeM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude_m'],
      )!,
      speedMph: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed_mph'],
      )!,
      heading: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}heading'],
      )!,
      accelX: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accel_x'],
      )!,
      accelY: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accel_y'],
      )!,
      accelZ: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accel_z'],
      )!,
      obdUpdate: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}obd_update'],
      )!,
      obd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}obd'],
      ),
      recordedAt: $SampleRowsTable.$converterrecordedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}recorded_at'],
        ),
      ),
    );
  }

  @override
  $SampleRowsTable createAlias(String alias) {
    return $SampleRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterrecordedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime?, int?> $converterrecordedAtn =
      NullAwareTypeConverter.wrap($converterrecordedAt);
}

class SampleRow extends DataClass implements Insertable<SampleRow> {
  final String id;
  final String sessionId;
  final String? lapId;
  final int? lapNumber;

  /// Seconds since session start — the sample's position on the playback
  /// timeline and the input to mini-sector division.
  final double elapsedS;
  final bool gpsUpdate;
  final double gpsDelaySeconds;
  final double accuracyM;
  final double lat;
  final double lng;
  final double altitudeM;
  final double speedMph;
  final double heading;

  /// Longitudinal G — braking and acceleration.
  final double accelX;

  /// Lateral G — cornering, the input to the racing-line colouring and the
  /// max-lateral-G stat neither exists on the summary.
  final double accelY;

  /// Vertical G, includes gravity.
  final double accelZ;
  final bool obdUpdate;

  /// Engine channels as a JSON object, null on every sample that did not carry
  /// a fresh reading — which is most of them, since an adapter answers far
  /// more slowly than fixes arrive. Playback fills the gaps forward.
  ///
  /// Text rather than columns for the same reason as on the recording side:
  /// the channel list is the driver's to choose, so a column per PID would
  /// mean a migration every time someone added one.
  final String? obd;
  final DateTime? recordedAt;
  const SampleRow({
    required this.id,
    required this.sessionId,
    this.lapId,
    this.lapNumber,
    required this.elapsedS,
    required this.gpsUpdate,
    required this.gpsDelaySeconds,
    required this.accuracyM,
    required this.lat,
    required this.lng,
    required this.altitudeM,
    required this.speedMph,
    required this.heading,
    required this.accelX,
    required this.accelY,
    required this.accelZ,
    required this.obdUpdate,
    this.obd,
    this.recordedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['session_id'] = Variable<String>(sessionId);
    if (!nullToAbsent || lapId != null) {
      map['lap_id'] = Variable<String>(lapId);
    }
    if (!nullToAbsent || lapNumber != null) {
      map['lap_number'] = Variable<int>(lapNumber);
    }
    map['elapsed_s'] = Variable<double>(elapsedS);
    map['gps_update'] = Variable<bool>(gpsUpdate);
    map['gps_delay_seconds'] = Variable<double>(gpsDelaySeconds);
    map['accuracy_m'] = Variable<double>(accuracyM);
    map['lat'] = Variable<double>(lat);
    map['lng'] = Variable<double>(lng);
    map['altitude_m'] = Variable<double>(altitudeM);
    map['speed_mph'] = Variable<double>(speedMph);
    map['heading'] = Variable<double>(heading);
    map['accel_x'] = Variable<double>(accelX);
    map['accel_y'] = Variable<double>(accelY);
    map['accel_z'] = Variable<double>(accelZ);
    map['obd_update'] = Variable<bool>(obdUpdate);
    if (!nullToAbsent || obd != null) {
      map['obd'] = Variable<String>(obd);
    }
    if (!nullToAbsent || recordedAt != null) {
      map['recorded_at'] = Variable<int>(
        $SampleRowsTable.$converterrecordedAtn.toSql(recordedAt),
      );
    }
    return map;
  }

  SampleRowsCompanion toCompanion(bool nullToAbsent) {
    return SampleRowsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      lapId: lapId == null && nullToAbsent
          ? const Value.absent()
          : Value(lapId),
      lapNumber: lapNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(lapNumber),
      elapsedS: Value(elapsedS),
      gpsUpdate: Value(gpsUpdate),
      gpsDelaySeconds: Value(gpsDelaySeconds),
      accuracyM: Value(accuracyM),
      lat: Value(lat),
      lng: Value(lng),
      altitudeM: Value(altitudeM),
      speedMph: Value(speedMph),
      heading: Value(heading),
      accelX: Value(accelX),
      accelY: Value(accelY),
      accelZ: Value(accelZ),
      obdUpdate: Value(obdUpdate),
      obd: obd == null && nullToAbsent ? const Value.absent() : Value(obd),
      recordedAt: recordedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(recordedAt),
    );
  }

  factory SampleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SampleRow(
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      lapId: serializer.fromJson<String?>(json['lapId']),
      lapNumber: serializer.fromJson<int?>(json['lapNumber']),
      elapsedS: serializer.fromJson<double>(json['elapsedS']),
      gpsUpdate: serializer.fromJson<bool>(json['gpsUpdate']),
      gpsDelaySeconds: serializer.fromJson<double>(json['gpsDelaySeconds']),
      accuracyM: serializer.fromJson<double>(json['accuracyM']),
      lat: serializer.fromJson<double>(json['lat']),
      lng: serializer.fromJson<double>(json['lng']),
      altitudeM: serializer.fromJson<double>(json['altitudeM']),
      speedMph: serializer.fromJson<double>(json['speedMph']),
      heading: serializer.fromJson<double>(json['heading']),
      accelX: serializer.fromJson<double>(json['accelX']),
      accelY: serializer.fromJson<double>(json['accelY']),
      accelZ: serializer.fromJson<double>(json['accelZ']),
      obdUpdate: serializer.fromJson<bool>(json['obdUpdate']),
      obd: serializer.fromJson<String?>(json['obd']),
      recordedAt: serializer.fromJson<DateTime?>(json['recordedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'lapId': serializer.toJson<String?>(lapId),
      'lapNumber': serializer.toJson<int?>(lapNumber),
      'elapsedS': serializer.toJson<double>(elapsedS),
      'gpsUpdate': serializer.toJson<bool>(gpsUpdate),
      'gpsDelaySeconds': serializer.toJson<double>(gpsDelaySeconds),
      'accuracyM': serializer.toJson<double>(accuracyM),
      'lat': serializer.toJson<double>(lat),
      'lng': serializer.toJson<double>(lng),
      'altitudeM': serializer.toJson<double>(altitudeM),
      'speedMph': serializer.toJson<double>(speedMph),
      'heading': serializer.toJson<double>(heading),
      'accelX': serializer.toJson<double>(accelX),
      'accelY': serializer.toJson<double>(accelY),
      'accelZ': serializer.toJson<double>(accelZ),
      'obdUpdate': serializer.toJson<bool>(obdUpdate),
      'obd': serializer.toJson<String?>(obd),
      'recordedAt': serializer.toJson<DateTime?>(recordedAt),
    };
  }

  SampleRow copyWith({
    String? id,
    String? sessionId,
    Value<String?> lapId = const Value.absent(),
    Value<int?> lapNumber = const Value.absent(),
    double? elapsedS,
    bool? gpsUpdate,
    double? gpsDelaySeconds,
    double? accuracyM,
    double? lat,
    double? lng,
    double? altitudeM,
    double? speedMph,
    double? heading,
    double? accelX,
    double? accelY,
    double? accelZ,
    bool? obdUpdate,
    Value<String?> obd = const Value.absent(),
    Value<DateTime?> recordedAt = const Value.absent(),
  }) => SampleRow(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    lapId: lapId.present ? lapId.value : this.lapId,
    lapNumber: lapNumber.present ? lapNumber.value : this.lapNumber,
    elapsedS: elapsedS ?? this.elapsedS,
    gpsUpdate: gpsUpdate ?? this.gpsUpdate,
    gpsDelaySeconds: gpsDelaySeconds ?? this.gpsDelaySeconds,
    accuracyM: accuracyM ?? this.accuracyM,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    altitudeM: altitudeM ?? this.altitudeM,
    speedMph: speedMph ?? this.speedMph,
    heading: heading ?? this.heading,
    accelX: accelX ?? this.accelX,
    accelY: accelY ?? this.accelY,
    accelZ: accelZ ?? this.accelZ,
    obdUpdate: obdUpdate ?? this.obdUpdate,
    obd: obd.present ? obd.value : this.obd,
    recordedAt: recordedAt.present ? recordedAt.value : this.recordedAt,
  );
  SampleRow copyWithCompanion(SampleRowsCompanion data) {
    return SampleRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      lapId: data.lapId.present ? data.lapId.value : this.lapId,
      lapNumber: data.lapNumber.present ? data.lapNumber.value : this.lapNumber,
      elapsedS: data.elapsedS.present ? data.elapsedS.value : this.elapsedS,
      gpsUpdate: data.gpsUpdate.present ? data.gpsUpdate.value : this.gpsUpdate,
      gpsDelaySeconds: data.gpsDelaySeconds.present
          ? data.gpsDelaySeconds.value
          : this.gpsDelaySeconds,
      accuracyM: data.accuracyM.present ? data.accuracyM.value : this.accuracyM,
      lat: data.lat.present ? data.lat.value : this.lat,
      lng: data.lng.present ? data.lng.value : this.lng,
      altitudeM: data.altitudeM.present ? data.altitudeM.value : this.altitudeM,
      speedMph: data.speedMph.present ? data.speedMph.value : this.speedMph,
      heading: data.heading.present ? data.heading.value : this.heading,
      accelX: data.accelX.present ? data.accelX.value : this.accelX,
      accelY: data.accelY.present ? data.accelY.value : this.accelY,
      accelZ: data.accelZ.present ? data.accelZ.value : this.accelZ,
      obdUpdate: data.obdUpdate.present ? data.obdUpdate.value : this.obdUpdate,
      obd: data.obd.present ? data.obd.value : this.obd,
      recordedAt: data.recordedAt.present
          ? data.recordedAt.value
          : this.recordedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SampleRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('lapId: $lapId, ')
          ..write('lapNumber: $lapNumber, ')
          ..write('elapsedS: $elapsedS, ')
          ..write('gpsUpdate: $gpsUpdate, ')
          ..write('gpsDelaySeconds: $gpsDelaySeconds, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMph: $speedMph, ')
          ..write('heading: $heading, ')
          ..write('accelX: $accelX, ')
          ..write('accelY: $accelY, ')
          ..write('accelZ: $accelZ, ')
          ..write('obdUpdate: $obdUpdate, ')
          ..write('obd: $obd, ')
          ..write('recordedAt: $recordedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    lapId,
    lapNumber,
    elapsedS,
    gpsUpdate,
    gpsDelaySeconds,
    accuracyM,
    lat,
    lng,
    altitudeM,
    speedMph,
    heading,
    accelX,
    accelY,
    accelZ,
    obdUpdate,
    obd,
    recordedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SampleRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.lapId == this.lapId &&
          other.lapNumber == this.lapNumber &&
          other.elapsedS == this.elapsedS &&
          other.gpsUpdate == this.gpsUpdate &&
          other.gpsDelaySeconds == this.gpsDelaySeconds &&
          other.accuracyM == this.accuracyM &&
          other.lat == this.lat &&
          other.lng == this.lng &&
          other.altitudeM == this.altitudeM &&
          other.speedMph == this.speedMph &&
          other.heading == this.heading &&
          other.accelX == this.accelX &&
          other.accelY == this.accelY &&
          other.accelZ == this.accelZ &&
          other.obdUpdate == this.obdUpdate &&
          other.obd == this.obd &&
          other.recordedAt == this.recordedAt);
}

class SampleRowsCompanion extends UpdateCompanion<SampleRow> {
  final Value<String> id;
  final Value<String> sessionId;
  final Value<String?> lapId;
  final Value<int?> lapNumber;
  final Value<double> elapsedS;
  final Value<bool> gpsUpdate;
  final Value<double> gpsDelaySeconds;
  final Value<double> accuracyM;
  final Value<double> lat;
  final Value<double> lng;
  final Value<double> altitudeM;
  final Value<double> speedMph;
  final Value<double> heading;
  final Value<double> accelX;
  final Value<double> accelY;
  final Value<double> accelZ;
  final Value<bool> obdUpdate;
  final Value<String?> obd;
  final Value<DateTime?> recordedAt;
  final Value<int> rowid;
  const SampleRowsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.lapId = const Value.absent(),
    this.lapNumber = const Value.absent(),
    this.elapsedS = const Value.absent(),
    this.gpsUpdate = const Value.absent(),
    this.gpsDelaySeconds = const Value.absent(),
    this.accuracyM = const Value.absent(),
    this.lat = const Value.absent(),
    this.lng = const Value.absent(),
    this.altitudeM = const Value.absent(),
    this.speedMph = const Value.absent(),
    this.heading = const Value.absent(),
    this.accelX = const Value.absent(),
    this.accelY = const Value.absent(),
    this.accelZ = const Value.absent(),
    this.obdUpdate = const Value.absent(),
    this.obd = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SampleRowsCompanion.insert({
    required String id,
    required String sessionId,
    this.lapId = const Value.absent(),
    this.lapNumber = const Value.absent(),
    required double elapsedS,
    this.gpsUpdate = const Value.absent(),
    this.gpsDelaySeconds = const Value.absent(),
    this.accuracyM = const Value.absent(),
    required double lat,
    required double lng,
    this.altitudeM = const Value.absent(),
    this.speedMph = const Value.absent(),
    this.heading = const Value.absent(),
    this.accelX = const Value.absent(),
    this.accelY = const Value.absent(),
    this.accelZ = const Value.absent(),
    this.obdUpdate = const Value.absent(),
    this.obd = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sessionId = Value(sessionId),
       elapsedS = Value(elapsedS),
       lat = Value(lat),
       lng = Value(lng);
  static Insertable<SampleRow> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<String>? lapId,
    Expression<int>? lapNumber,
    Expression<double>? elapsedS,
    Expression<bool>? gpsUpdate,
    Expression<double>? gpsDelaySeconds,
    Expression<double>? accuracyM,
    Expression<double>? lat,
    Expression<double>? lng,
    Expression<double>? altitudeM,
    Expression<double>? speedMph,
    Expression<double>? heading,
    Expression<double>? accelX,
    Expression<double>? accelY,
    Expression<double>? accelZ,
    Expression<bool>? obdUpdate,
    Expression<String>? obd,
    Expression<int>? recordedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (lapId != null) 'lap_id': lapId,
      if (lapNumber != null) 'lap_number': lapNumber,
      if (elapsedS != null) 'elapsed_s': elapsedS,
      if (gpsUpdate != null) 'gps_update': gpsUpdate,
      if (gpsDelaySeconds != null) 'gps_delay_seconds': gpsDelaySeconds,
      if (accuracyM != null) 'accuracy_m': accuracyM,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (altitudeM != null) 'altitude_m': altitudeM,
      if (speedMph != null) 'speed_mph': speedMph,
      if (heading != null) 'heading': heading,
      if (accelX != null) 'accel_x': accelX,
      if (accelY != null) 'accel_y': accelY,
      if (accelZ != null) 'accel_z': accelZ,
      if (obdUpdate != null) 'obd_update': obdUpdate,
      if (obd != null) 'obd': obd,
      if (recordedAt != null) 'recorded_at': recordedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SampleRowsCompanion copyWith({
    Value<String>? id,
    Value<String>? sessionId,
    Value<String?>? lapId,
    Value<int?>? lapNumber,
    Value<double>? elapsedS,
    Value<bool>? gpsUpdate,
    Value<double>? gpsDelaySeconds,
    Value<double>? accuracyM,
    Value<double>? lat,
    Value<double>? lng,
    Value<double>? altitudeM,
    Value<double>? speedMph,
    Value<double>? heading,
    Value<double>? accelX,
    Value<double>? accelY,
    Value<double>? accelZ,
    Value<bool>? obdUpdate,
    Value<String?>? obd,
    Value<DateTime?>? recordedAt,
    Value<int>? rowid,
  }) {
    return SampleRowsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      lapId: lapId ?? this.lapId,
      lapNumber: lapNumber ?? this.lapNumber,
      elapsedS: elapsedS ?? this.elapsedS,
      gpsUpdate: gpsUpdate ?? this.gpsUpdate,
      gpsDelaySeconds: gpsDelaySeconds ?? this.gpsDelaySeconds,
      accuracyM: accuracyM ?? this.accuracyM,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      altitudeM: altitudeM ?? this.altitudeM,
      speedMph: speedMph ?? this.speedMph,
      heading: heading ?? this.heading,
      accelX: accelX ?? this.accelX,
      accelY: accelY ?? this.accelY,
      accelZ: accelZ ?? this.accelZ,
      obdUpdate: obdUpdate ?? this.obdUpdate,
      obd: obd ?? this.obd,
      recordedAt: recordedAt ?? this.recordedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (lapId.present) {
      map['lap_id'] = Variable<String>(lapId.value);
    }
    if (lapNumber.present) {
      map['lap_number'] = Variable<int>(lapNumber.value);
    }
    if (elapsedS.present) {
      map['elapsed_s'] = Variable<double>(elapsedS.value);
    }
    if (gpsUpdate.present) {
      map['gps_update'] = Variable<bool>(gpsUpdate.value);
    }
    if (gpsDelaySeconds.present) {
      map['gps_delay_seconds'] = Variable<double>(gpsDelaySeconds.value);
    }
    if (accuracyM.present) {
      map['accuracy_m'] = Variable<double>(accuracyM.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lng.present) {
      map['lng'] = Variable<double>(lng.value);
    }
    if (altitudeM.present) {
      map['altitude_m'] = Variable<double>(altitudeM.value);
    }
    if (speedMph.present) {
      map['speed_mph'] = Variable<double>(speedMph.value);
    }
    if (heading.present) {
      map['heading'] = Variable<double>(heading.value);
    }
    if (accelX.present) {
      map['accel_x'] = Variable<double>(accelX.value);
    }
    if (accelY.present) {
      map['accel_y'] = Variable<double>(accelY.value);
    }
    if (accelZ.present) {
      map['accel_z'] = Variable<double>(accelZ.value);
    }
    if (obdUpdate.present) {
      map['obd_update'] = Variable<bool>(obdUpdate.value);
    }
    if (obd.present) {
      map['obd'] = Variable<String>(obd.value);
    }
    if (recordedAt.present) {
      map['recorded_at'] = Variable<int>(
        $SampleRowsTable.$converterrecordedAtn.toSql(recordedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SampleRowsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('lapId: $lapId, ')
          ..write('lapNumber: $lapNumber, ')
          ..write('elapsedS: $elapsedS, ')
          ..write('gpsUpdate: $gpsUpdate, ')
          ..write('gpsDelaySeconds: $gpsDelaySeconds, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMph: $speedMph, ')
          ..write('heading: $heading, ')
          ..write('accelX: $accelX, ')
          ..write('accelY: $accelY, ')
          ..write('accelZ: $accelZ, ')
          ..write('obdUpdate: $obdUpdate, ')
          ..write('obd: $obd, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordedSessionRowsTable extends RecordedSessionRows
    with TableInfo<$RecordedSessionRowsTable, RecordedSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordedSessionRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackConfigIdMeta = const VerificationMeta(
    'trackConfigId',
  );
  @override
  late final GeneratedColumn<String> trackConfigId = GeneratedColumn<String>(
    'track_config_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sessionTypeMeta = const VerificationMeta(
    'sessionType',
  );
  @override
  late final GeneratedColumn<String> sessionType = GeneratedColumn<String>(
    'session_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('circuit'),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> startedAt =
      GeneratedColumn<int>(
        'started_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($RecordedSessionRowsTable.$converterstartedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> endedAt =
      GeneratedColumn<int>(
        'ended_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($RecordedSessionRowsTable.$converterendedAtn);
  static const VerificationMeta _uploadStateMeta = const VerificationMeta(
    'uploadState',
  );
  @override
  late final GeneratedColumn<String> uploadState = GeneratedColumn<String>(
    'upload_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remoteSessionIdMeta = const VerificationMeta(
    'remoteSessionId',
  );
  @override
  late final GeneratedColumn<String> remoteSessionId = GeneratedColumn<String>(
    'remote_session_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _failureMessageMeta = const VerificationMeta(
    'failureMessage',
  );
  @override
  late final GeneratedColumn<String> failureMessage = GeneratedColumn<String>(
    'failure_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>(
        'created_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($RecordedSessionRowsTable.$convertercreatedAt);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackConfigId,
    sessionType,
    startedAt,
    endedAt,
    uploadState,
    remoteSessionId,
    failureMessage,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recorded_session_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordedSessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_config_id')) {
      context.handle(
        _trackConfigIdMeta,
        trackConfigId.isAcceptableOrUnknown(
          data['track_config_id']!,
          _trackConfigIdMeta,
        ),
      );
    }
    if (data.containsKey('session_type')) {
      context.handle(
        _sessionTypeMeta,
        sessionType.isAcceptableOrUnknown(
          data['session_type']!,
          _sessionTypeMeta,
        ),
      );
    }
    if (data.containsKey('upload_state')) {
      context.handle(
        _uploadStateMeta,
        uploadState.isAcceptableOrUnknown(
          data['upload_state']!,
          _uploadStateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_uploadStateMeta);
    }
    if (data.containsKey('remote_session_id')) {
      context.handle(
        _remoteSessionIdMeta,
        remoteSessionId.isAcceptableOrUnknown(
          data['remote_session_id']!,
          _remoteSessionIdMeta,
        ),
      );
    }
    if (data.containsKey('failure_message')) {
      context.handle(
        _failureMessageMeta,
        failureMessage.isAcceptableOrUnknown(
          data['failure_message']!,
          _failureMessageMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordedSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordedSessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackConfigId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_config_id'],
      ),
      sessionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_type'],
      )!,
      startedAt: $RecordedSessionRowsTable.$converterstartedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}started_at'],
        )!,
      ),
      endedAt: $RecordedSessionRowsTable.$converterendedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}ended_at'],
        ),
      ),
      uploadState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}upload_state'],
      )!,
      remoteSessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_session_id'],
      ),
      failureMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure_message'],
      ),
      createdAt: $RecordedSessionRowsTable.$convertercreatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}created_at'],
        )!,
      ),
    );
  }

  @override
  $RecordedSessionRowsTable createAlias(String alias) {
    return $RecordedSessionRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterstartedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime, int> $converterendedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime?, int?> $converterendedAtn =
      NullAwareTypeConverter.wrap($converterendedAt);
  static TypeConverter<DateTime, int> $convertercreatedAt =
      const EpochMillisConverter();
}

class RecordedSessionRow extends DataClass
    implements Insertable<RecordedSessionRow> {
  /// Generated on-device. Not the server's session id — that arrives later, as
  /// [remoteSessionId], and only if the upload succeeds.
  final String id;

  /// The layout the driver picked before arming the timer. Nullable for the
  /// same reason as on the wire: the server permits a session with no config,
  /// and a track deleted upstream shouldn't strand a recording locally.
  final String? trackConfigId;

  /// The discipline the driver chose before arming the timer, by its wire
  /// name. Not nullable: `POST /sessions/backfill` requires it, so a row that
  /// reached this table without one could never be uploaded.
  ///
  /// The default is what backfills rows written before this column existed —
  /// every one of them was a circuit session, because nothing else could be
  /// recorded then. Perseus defaulted its own column the same way and for the
  /// same reason.
  final String sessionType;
  final DateTime startedAt;

  /// Null while recording is still in progress. A row in this state on app
  /// start is a crashed session, and its samples are still worth uploading.
  final DateTime? endedAt;

  /// One of [RecordingUploadState]'s names. Stored as text so an unrecognised
  /// future value round-trips through an older build rather than crashing it,
  /// the same reasoning as `SessionRows.status`.
  final String uploadState;

  /// The server's session id, set once backfill has returned.
  final String? remoteSessionId;

  /// Why the last upload attempt failed, for the retry affordance to explain
  /// itself. Not an [AppFailure] — this crosses a process restart, and only
  /// the already-localised message survives that.
  final String? failureMessage;
  final DateTime createdAt;
  const RecordedSessionRow({
    required this.id,
    this.trackConfigId,
    required this.sessionType,
    required this.startedAt,
    this.endedAt,
    required this.uploadState,
    this.remoteSessionId,
    this.failureMessage,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || trackConfigId != null) {
      map['track_config_id'] = Variable<String>(trackConfigId);
    }
    map['session_type'] = Variable<String>(sessionType);
    {
      map['started_at'] = Variable<int>(
        $RecordedSessionRowsTable.$converterstartedAt.toSql(startedAt),
      );
    }
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<int>(
        $RecordedSessionRowsTable.$converterendedAtn.toSql(endedAt),
      );
    }
    map['upload_state'] = Variable<String>(uploadState);
    if (!nullToAbsent || remoteSessionId != null) {
      map['remote_session_id'] = Variable<String>(remoteSessionId);
    }
    if (!nullToAbsent || failureMessage != null) {
      map['failure_message'] = Variable<String>(failureMessage);
    }
    {
      map['created_at'] = Variable<int>(
        $RecordedSessionRowsTable.$convertercreatedAt.toSql(createdAt),
      );
    }
    return map;
  }

  RecordedSessionRowsCompanion toCompanion(bool nullToAbsent) {
    return RecordedSessionRowsCompanion(
      id: Value(id),
      trackConfigId: trackConfigId == null && nullToAbsent
          ? const Value.absent()
          : Value(trackConfigId),
      sessionType: Value(sessionType),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      uploadState: Value(uploadState),
      remoteSessionId: remoteSessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteSessionId),
      failureMessage: failureMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(failureMessage),
      createdAt: Value(createdAt),
    );
  }

  factory RecordedSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordedSessionRow(
      id: serializer.fromJson<String>(json['id']),
      trackConfigId: serializer.fromJson<String?>(json['trackConfigId']),
      sessionType: serializer.fromJson<String>(json['sessionType']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      uploadState: serializer.fromJson<String>(json['uploadState']),
      remoteSessionId: serializer.fromJson<String?>(json['remoteSessionId']),
      failureMessage: serializer.fromJson<String?>(json['failureMessage']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackConfigId': serializer.toJson<String?>(trackConfigId),
      'sessionType': serializer.toJson<String>(sessionType),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'uploadState': serializer.toJson<String>(uploadState),
      'remoteSessionId': serializer.toJson<String?>(remoteSessionId),
      'failureMessage': serializer.toJson<String?>(failureMessage),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  RecordedSessionRow copyWith({
    String? id,
    Value<String?> trackConfigId = const Value.absent(),
    String? sessionType,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    String? uploadState,
    Value<String?> remoteSessionId = const Value.absent(),
    Value<String?> failureMessage = const Value.absent(),
    DateTime? createdAt,
  }) => RecordedSessionRow(
    id: id ?? this.id,
    trackConfigId: trackConfigId.present
        ? trackConfigId.value
        : this.trackConfigId,
    sessionType: sessionType ?? this.sessionType,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    uploadState: uploadState ?? this.uploadState,
    remoteSessionId: remoteSessionId.present
        ? remoteSessionId.value
        : this.remoteSessionId,
    failureMessage: failureMessage.present
        ? failureMessage.value
        : this.failureMessage,
    createdAt: createdAt ?? this.createdAt,
  );
  RecordedSessionRow copyWithCompanion(RecordedSessionRowsCompanion data) {
    return RecordedSessionRow(
      id: data.id.present ? data.id.value : this.id,
      trackConfigId: data.trackConfigId.present
          ? data.trackConfigId.value
          : this.trackConfigId,
      sessionType: data.sessionType.present
          ? data.sessionType.value
          : this.sessionType,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      uploadState: data.uploadState.present
          ? data.uploadState.value
          : this.uploadState,
      remoteSessionId: data.remoteSessionId.present
          ? data.remoteSessionId.value
          : this.remoteSessionId,
      failureMessage: data.failureMessage.present
          ? data.failureMessage.value
          : this.failureMessage,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordedSessionRow(')
          ..write('id: $id, ')
          ..write('trackConfigId: $trackConfigId, ')
          ..write('sessionType: $sessionType, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('uploadState: $uploadState, ')
          ..write('remoteSessionId: $remoteSessionId, ')
          ..write('failureMessage: $failureMessage, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    trackConfigId,
    sessionType,
    startedAt,
    endedAt,
    uploadState,
    remoteSessionId,
    failureMessage,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordedSessionRow &&
          other.id == this.id &&
          other.trackConfigId == this.trackConfigId &&
          other.sessionType == this.sessionType &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.uploadState == this.uploadState &&
          other.remoteSessionId == this.remoteSessionId &&
          other.failureMessage == this.failureMessage &&
          other.createdAt == this.createdAt);
}

class RecordedSessionRowsCompanion extends UpdateCompanion<RecordedSessionRow> {
  final Value<String> id;
  final Value<String?> trackConfigId;
  final Value<String> sessionType;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String> uploadState;
  final Value<String?> remoteSessionId;
  final Value<String?> failureMessage;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const RecordedSessionRowsCompanion({
    this.id = const Value.absent(),
    this.trackConfigId = const Value.absent(),
    this.sessionType = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.uploadState = const Value.absent(),
    this.remoteSessionId = const Value.absent(),
    this.failureMessage = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordedSessionRowsCompanion.insert({
    required String id,
    this.trackConfigId = const Value.absent(),
    this.sessionType = const Value.absent(),
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    required String uploadState,
    this.remoteSessionId = const Value.absent(),
    this.failureMessage = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       startedAt = Value(startedAt),
       uploadState = Value(uploadState),
       createdAt = Value(createdAt);
  static Insertable<RecordedSessionRow> custom({
    Expression<String>? id,
    Expression<String>? trackConfigId,
    Expression<String>? sessionType,
    Expression<int>? startedAt,
    Expression<int>? endedAt,
    Expression<String>? uploadState,
    Expression<String>? remoteSessionId,
    Expression<String>? failureMessage,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackConfigId != null) 'track_config_id': trackConfigId,
      if (sessionType != null) 'session_type': sessionType,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (uploadState != null) 'upload_state': uploadState,
      if (remoteSessionId != null) 'remote_session_id': remoteSessionId,
      if (failureMessage != null) 'failure_message': failureMessage,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordedSessionRowsCompanion copyWith({
    Value<String>? id,
    Value<String?>? trackConfigId,
    Value<String>? sessionType,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<String>? uploadState,
    Value<String?>? remoteSessionId,
    Value<String?>? failureMessage,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return RecordedSessionRowsCompanion(
      id: id ?? this.id,
      trackConfigId: trackConfigId ?? this.trackConfigId,
      sessionType: sessionType ?? this.sessionType,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      uploadState: uploadState ?? this.uploadState,
      remoteSessionId: remoteSessionId ?? this.remoteSessionId,
      failureMessage: failureMessage ?? this.failureMessage,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackConfigId.present) {
      map['track_config_id'] = Variable<String>(trackConfigId.value);
    }
    if (sessionType.present) {
      map['session_type'] = Variable<String>(sessionType.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<int>(
        $RecordedSessionRowsTable.$converterstartedAt.toSql(startedAt.value),
      );
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<int>(
        $RecordedSessionRowsTable.$converterendedAtn.toSql(endedAt.value),
      );
    }
    if (uploadState.present) {
      map['upload_state'] = Variable<String>(uploadState.value);
    }
    if (remoteSessionId.present) {
      map['remote_session_id'] = Variable<String>(remoteSessionId.value);
    }
    if (failureMessage.present) {
      map['failure_message'] = Variable<String>(failureMessage.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
        $RecordedSessionRowsTable.$convertercreatedAt.toSql(createdAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordedSessionRowsCompanion(')
          ..write('id: $id, ')
          ..write('trackConfigId: $trackConfigId, ')
          ..write('sessionType: $sessionType, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('uploadState: $uploadState, ')
          ..write('remoteSessionId: $remoteSessionId, ')
          ..write('failureMessage: $failureMessage, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordedLapRowsTable extends RecordedLapRows
    with TableInfo<$RecordedLapRowsTable, RecordedLapRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordedLapRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  @override
  late final GeneratedColumn<String> recordingId = GeneratedColumn<String>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recorded_session_rows (id)',
    ),
  );
  static const VerificationMeta _lapNumberMeta = const VerificationMeta(
    'lapNumber',
  );
  @override
  late final GeneratedColumn<int> lapNumber = GeneratedColumn<int>(
    'lap_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> startedAt =
      GeneratedColumn<int>(
        'started_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($RecordedLapRowsTable.$converterstartedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> endedAt =
      GeneratedColumn<int>(
        'ended_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($RecordedLapRowsTable.$converterendedAtn);
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    recordingId,
    lapNumber,
    startedAt,
    endedAt,
    durationMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recorded_lap_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordedLapRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('lap_number')) {
      context.handle(
        _lapNumberMeta,
        lapNumber.isAcceptableOrUnknown(data['lap_number']!, _lapNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_lapNumberMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {recordingId, lapNumber};
  @override
  RecordedLapRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordedLapRow(
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recording_id'],
      )!,
      lapNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lap_number'],
      )!,
      startedAt: $RecordedLapRowsTable.$converterstartedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}started_at'],
        )!,
      ),
      endedAt: $RecordedLapRowsTable.$converterendedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}ended_at'],
        ),
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
    );
  }

  @override
  $RecordedLapRowsTable createAlias(String alias) {
    return $RecordedLapRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterstartedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime, int> $converterendedAt =
      const EpochMillisConverter();
  static TypeConverter<DateTime?, int?> $converterendedAtn =
      NullAwareTypeConverter.wrap($converterendedAt);
}

class RecordedLapRow extends DataClass implements Insertable<RecordedLapRow> {
  final String recordingId;

  /// `0` is the out-lap. Part of the key, so a replayed crossing updates the
  /// lap it names rather than adding a second row the server would 400 on.
  final int lapNumber;
  final DateTime startedAt;

  /// Null until a crossing closes the lap, and null for good on the in-lap.
  final DateTime? endedAt;

  /// The measured interval, not `endedAt - startedAt` for someone to subtract
  /// later. Null exactly when [endedAt] is.
  final int? durationMs;
  const RecordedLapRow({
    required this.recordingId,
    required this.lapNumber,
    required this.startedAt,
    this.endedAt,
    this.durationMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['recording_id'] = Variable<String>(recordingId);
    map['lap_number'] = Variable<int>(lapNumber);
    {
      map['started_at'] = Variable<int>(
        $RecordedLapRowsTable.$converterstartedAt.toSql(startedAt),
      );
    }
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<int>(
        $RecordedLapRowsTable.$converterendedAtn.toSql(endedAt),
      );
    }
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    return map;
  }

  RecordedLapRowsCompanion toCompanion(bool nullToAbsent) {
    return RecordedLapRowsCompanion(
      recordingId: Value(recordingId),
      lapNumber: Value(lapNumber),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
    );
  }

  factory RecordedLapRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordedLapRow(
      recordingId: serializer.fromJson<String>(json['recordingId']),
      lapNumber: serializer.fromJson<int>(json['lapNumber']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'recordingId': serializer.toJson<String>(recordingId),
      'lapNumber': serializer.toJson<int>(lapNumber),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'durationMs': serializer.toJson<int?>(durationMs),
    };
  }

  RecordedLapRow copyWith({
    String? recordingId,
    int? lapNumber,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    Value<int?> durationMs = const Value.absent(),
  }) => RecordedLapRow(
    recordingId: recordingId ?? this.recordingId,
    lapNumber: lapNumber ?? this.lapNumber,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
  );
  RecordedLapRow copyWithCompanion(RecordedLapRowsCompanion data) {
    return RecordedLapRow(
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
      lapNumber: data.lapNumber.present ? data.lapNumber.value : this.lapNumber,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordedLapRow(')
          ..write('recordingId: $recordingId, ')
          ..write('lapNumber: $lapNumber, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('durationMs: $durationMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(recordingId, lapNumber, startedAt, endedAt, durationMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordedLapRow &&
          other.recordingId == this.recordingId &&
          other.lapNumber == this.lapNumber &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.durationMs == this.durationMs);
}

class RecordedLapRowsCompanion extends UpdateCompanion<RecordedLapRow> {
  final Value<String> recordingId;
  final Value<int> lapNumber;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<int?> durationMs;
  final Value<int> rowid;
  const RecordedLapRowsCompanion({
    this.recordingId = const Value.absent(),
    this.lapNumber = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordedLapRowsCompanion.insert({
    required String recordingId,
    required int lapNumber,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : recordingId = Value(recordingId),
       lapNumber = Value(lapNumber),
       startedAt = Value(startedAt);
  static Insertable<RecordedLapRow> custom({
    Expression<String>? recordingId,
    Expression<int>? lapNumber,
    Expression<int>? startedAt,
    Expression<int>? endedAt,
    Expression<int>? durationMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (recordingId != null) 'recording_id': recordingId,
      if (lapNumber != null) 'lap_number': lapNumber,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordedLapRowsCompanion copyWith({
    Value<String>? recordingId,
    Value<int>? lapNumber,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<int?>? durationMs,
    Value<int>? rowid,
  }) {
    return RecordedLapRowsCompanion(
      recordingId: recordingId ?? this.recordingId,
      lapNumber: lapNumber ?? this.lapNumber,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      durationMs: durationMs ?? this.durationMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (recordingId.present) {
      map['recording_id'] = Variable<String>(recordingId.value);
    }
    if (lapNumber.present) {
      map['lap_number'] = Variable<int>(lapNumber.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<int>(
        $RecordedLapRowsTable.$converterstartedAt.toSql(startedAt.value),
      );
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<int>(
        $RecordedLapRowsTable.$converterendedAtn.toSql(endedAt.value),
      );
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordedLapRowsCompanion(')
          ..write('recordingId: $recordingId, ')
          ..write('lapNumber: $lapNumber, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordedSampleRowsTable extends RecordedSampleRows
    with TableInfo<$RecordedSampleRowsTable, RecordedSampleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordedSampleRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  @override
  late final GeneratedColumn<String> recordingId = GeneratedColumn<String>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recorded_session_rows (id)',
    ),
  );
  static const VerificationMeta _lapNumberMeta = const VerificationMeta(
    'lapNumber',
  );
  @override
  late final GeneratedColumn<int> lapNumber = GeneratedColumn<int>(
    'lap_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _elapsedSMeta = const VerificationMeta(
    'elapsedS',
  );
  @override
  late final GeneratedColumn<double> elapsedS = GeneratedColumn<double>(
    'elapsed_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lngMeta = const VerificationMeta('lng');
  @override
  late final GeneratedColumn<double> lng = GeneratedColumn<double>(
    'lng',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accuracyMMeta = const VerificationMeta(
    'accuracyM',
  );
  @override
  late final GeneratedColumn<double> accuracyM = GeneratedColumn<double>(
    'accuracy_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _altitudeMMeta = const VerificationMeta(
    'altitudeM',
  );
  @override
  late final GeneratedColumn<double> altitudeM = GeneratedColumn<double>(
    'altitude_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _speedMphMeta = const VerificationMeta(
    'speedMph',
  );
  @override
  late final GeneratedColumn<double> speedMph = GeneratedColumn<double>(
    'speed_mph',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _headingMeta = const VerificationMeta(
    'heading',
  );
  @override
  late final GeneratedColumn<double> heading = GeneratedColumn<double>(
    'heading',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _accelXMeta = const VerificationMeta('accelX');
  @override
  late final GeneratedColumn<double> accelX = GeneratedColumn<double>(
    'accel_x',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _accelYMeta = const VerificationMeta('accelY');
  @override
  late final GeneratedColumn<double> accelY = GeneratedColumn<double>(
    'accel_y',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _accelZMeta = const VerificationMeta('accelZ');
  @override
  late final GeneratedColumn<double> accelZ = GeneratedColumn<double>(
    'accel_z',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _obdMeta = const VerificationMeta('obd');
  @override
  late final GeneratedColumn<String> obd = GeneratedColumn<String>(
    'obd',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _obdUpdateMeta = const VerificationMeta(
    'obdUpdate',
  );
  @override
  late final GeneratedColumn<bool> obdUpdate = GeneratedColumn<bool>(
    'obd_update',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("obd_update" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> recordedAt =
      GeneratedColumn<int>(
        'recorded_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($RecordedSampleRowsTable.$converterrecordedAt);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordingId,
    lapNumber,
    elapsedS,
    lat,
    lng,
    accuracyM,
    altitudeM,
    speedMph,
    heading,
    accelX,
    accelY,
    accelZ,
    obd,
    obdUpdate,
    recordedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recorded_sample_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordedSampleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('lap_number')) {
      context.handle(
        _lapNumberMeta,
        lapNumber.isAcceptableOrUnknown(data['lap_number']!, _lapNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_lapNumberMeta);
    }
    if (data.containsKey('elapsed_s')) {
      context.handle(
        _elapsedSMeta,
        elapsedS.isAcceptableOrUnknown(data['elapsed_s']!, _elapsedSMeta),
      );
    } else if (isInserting) {
      context.missing(_elapsedSMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lng')) {
      context.handle(
        _lngMeta,
        lng.isAcceptableOrUnknown(data['lng']!, _lngMeta),
      );
    } else if (isInserting) {
      context.missing(_lngMeta);
    }
    if (data.containsKey('accuracy_m')) {
      context.handle(
        _accuracyMMeta,
        accuracyM.isAcceptableOrUnknown(data['accuracy_m']!, _accuracyMMeta),
      );
    }
    if (data.containsKey('altitude_m')) {
      context.handle(
        _altitudeMMeta,
        altitudeM.isAcceptableOrUnknown(data['altitude_m']!, _altitudeMMeta),
      );
    }
    if (data.containsKey('speed_mph')) {
      context.handle(
        _speedMphMeta,
        speedMph.isAcceptableOrUnknown(data['speed_mph']!, _speedMphMeta),
      );
    }
    if (data.containsKey('heading')) {
      context.handle(
        _headingMeta,
        heading.isAcceptableOrUnknown(data['heading']!, _headingMeta),
      );
    }
    if (data.containsKey('accel_x')) {
      context.handle(
        _accelXMeta,
        accelX.isAcceptableOrUnknown(data['accel_x']!, _accelXMeta),
      );
    }
    if (data.containsKey('accel_y')) {
      context.handle(
        _accelYMeta,
        accelY.isAcceptableOrUnknown(data['accel_y']!, _accelYMeta),
      );
    }
    if (data.containsKey('accel_z')) {
      context.handle(
        _accelZMeta,
        accelZ.isAcceptableOrUnknown(data['accel_z']!, _accelZMeta),
      );
    }
    if (data.containsKey('obd')) {
      context.handle(
        _obdMeta,
        obd.isAcceptableOrUnknown(data['obd']!, _obdMeta),
      );
    }
    if (data.containsKey('obd_update')) {
      context.handle(
        _obdUpdateMeta,
        obdUpdate.isAcceptableOrUnknown(data['obd_update']!, _obdUpdateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordedSampleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordedSampleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recording_id'],
      )!,
      lapNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lap_number'],
      )!,
      elapsedS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}elapsed_s'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      lng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lng'],
      )!,
      accuracyM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy_m'],
      )!,
      altitudeM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude_m'],
      )!,
      speedMph: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed_mph'],
      )!,
      heading: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}heading'],
      )!,
      accelX: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accel_x'],
      )!,
      accelY: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accel_y'],
      )!,
      accelZ: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accel_z'],
      )!,
      obd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}obd'],
      ),
      obdUpdate: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}obd_update'],
      )!,
      recordedAt: $RecordedSampleRowsTable.$converterrecordedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}recorded_at'],
        )!,
      ),
    );
  }

  @override
  $RecordedSampleRowsTable createAlias(String alias) {
    return $RecordedSampleRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterrecordedAt =
      const EpochMillisConverter();
}

class RecordedSampleRow extends DataClass
    implements Insertable<RecordedSampleRow> {
  final int id;
  final String recordingId;

  /// `0` is the out-lap, matching the backend's own convention: Perseus
  /// excludes lap 0 from every summary statistic, so arming the timer starts
  /// lap 0 and the first start-line crossing starts lap 1.
  final int lapNumber;

  /// Seconds since the session started. Floored just above zero on upload —
  /// Go's `binding:"required"` on a float64 rejects an exact 0.0 and fails the
  /// whole request.
  final double elapsedS;
  final double lat;
  final double lng;
  final double accuracyM;
  final double altitudeM;
  final double speedMph;
  final double heading;

  /// Longitudinal G, derived from the rate of change of speed. The device has
  /// no IMU input, so this is computed rather than measured — see
  /// `derived_acceleration.dart`.
  final double accelX;

  /// Lateral G, derived from speed and the rate of change of heading. Perseus
  /// scores handling from this, so sending zeros would zero a quarter of the
  /// overall score.
  final double accelY;

  /// Vertical G. Always 1.0 — gravity and nothing else, since there is no
  /// accelerometer to report anything better.
  final double accelZ;

  /// Engine channels as a JSON object, or null on every sample that did not
  /// bring a fresh reading — which is most of them, since an OBD adapter
  /// answers far more slowly than fixes arrive.
  ///
  /// Stored as text rather than as columns because the channel list is the
  /// driver's to choose: a column per PID would mean a migration every time
  /// someone added one.
  final String? obd;
  final bool obdUpdate;

  /// The provider's timestamp, not the moment Dart saw the fix. The server
  /// derives lap durations from these, so they are the authority.
  final DateTime recordedAt;
  const RecordedSampleRow({
    required this.id,
    required this.recordingId,
    required this.lapNumber,
    required this.elapsedS,
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.altitudeM,
    required this.speedMph,
    required this.heading,
    required this.accelX,
    required this.accelY,
    required this.accelZ,
    this.obd,
    required this.obdUpdate,
    required this.recordedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['recording_id'] = Variable<String>(recordingId);
    map['lap_number'] = Variable<int>(lapNumber);
    map['elapsed_s'] = Variable<double>(elapsedS);
    map['lat'] = Variable<double>(lat);
    map['lng'] = Variable<double>(lng);
    map['accuracy_m'] = Variable<double>(accuracyM);
    map['altitude_m'] = Variable<double>(altitudeM);
    map['speed_mph'] = Variable<double>(speedMph);
    map['heading'] = Variable<double>(heading);
    map['accel_x'] = Variable<double>(accelX);
    map['accel_y'] = Variable<double>(accelY);
    map['accel_z'] = Variable<double>(accelZ);
    if (!nullToAbsent || obd != null) {
      map['obd'] = Variable<String>(obd);
    }
    map['obd_update'] = Variable<bool>(obdUpdate);
    {
      map['recorded_at'] = Variable<int>(
        $RecordedSampleRowsTable.$converterrecordedAt.toSql(recordedAt),
      );
    }
    return map;
  }

  RecordedSampleRowsCompanion toCompanion(bool nullToAbsent) {
    return RecordedSampleRowsCompanion(
      id: Value(id),
      recordingId: Value(recordingId),
      lapNumber: Value(lapNumber),
      elapsedS: Value(elapsedS),
      lat: Value(lat),
      lng: Value(lng),
      accuracyM: Value(accuracyM),
      altitudeM: Value(altitudeM),
      speedMph: Value(speedMph),
      heading: Value(heading),
      accelX: Value(accelX),
      accelY: Value(accelY),
      accelZ: Value(accelZ),
      obd: obd == null && nullToAbsent ? const Value.absent() : Value(obd),
      obdUpdate: Value(obdUpdate),
      recordedAt: Value(recordedAt),
    );
  }

  factory RecordedSampleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordedSampleRow(
      id: serializer.fromJson<int>(json['id']),
      recordingId: serializer.fromJson<String>(json['recordingId']),
      lapNumber: serializer.fromJson<int>(json['lapNumber']),
      elapsedS: serializer.fromJson<double>(json['elapsedS']),
      lat: serializer.fromJson<double>(json['lat']),
      lng: serializer.fromJson<double>(json['lng']),
      accuracyM: serializer.fromJson<double>(json['accuracyM']),
      altitudeM: serializer.fromJson<double>(json['altitudeM']),
      speedMph: serializer.fromJson<double>(json['speedMph']),
      heading: serializer.fromJson<double>(json['heading']),
      accelX: serializer.fromJson<double>(json['accelX']),
      accelY: serializer.fromJson<double>(json['accelY']),
      accelZ: serializer.fromJson<double>(json['accelZ']),
      obd: serializer.fromJson<String?>(json['obd']),
      obdUpdate: serializer.fromJson<bool>(json['obdUpdate']),
      recordedAt: serializer.fromJson<DateTime>(json['recordedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'recordingId': serializer.toJson<String>(recordingId),
      'lapNumber': serializer.toJson<int>(lapNumber),
      'elapsedS': serializer.toJson<double>(elapsedS),
      'lat': serializer.toJson<double>(lat),
      'lng': serializer.toJson<double>(lng),
      'accuracyM': serializer.toJson<double>(accuracyM),
      'altitudeM': serializer.toJson<double>(altitudeM),
      'speedMph': serializer.toJson<double>(speedMph),
      'heading': serializer.toJson<double>(heading),
      'accelX': serializer.toJson<double>(accelX),
      'accelY': serializer.toJson<double>(accelY),
      'accelZ': serializer.toJson<double>(accelZ),
      'obd': serializer.toJson<String?>(obd),
      'obdUpdate': serializer.toJson<bool>(obdUpdate),
      'recordedAt': serializer.toJson<DateTime>(recordedAt),
    };
  }

  RecordedSampleRow copyWith({
    int? id,
    String? recordingId,
    int? lapNumber,
    double? elapsedS,
    double? lat,
    double? lng,
    double? accuracyM,
    double? altitudeM,
    double? speedMph,
    double? heading,
    double? accelX,
    double? accelY,
    double? accelZ,
    Value<String?> obd = const Value.absent(),
    bool? obdUpdate,
    DateTime? recordedAt,
  }) => RecordedSampleRow(
    id: id ?? this.id,
    recordingId: recordingId ?? this.recordingId,
    lapNumber: lapNumber ?? this.lapNumber,
    elapsedS: elapsedS ?? this.elapsedS,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    accuracyM: accuracyM ?? this.accuracyM,
    altitudeM: altitudeM ?? this.altitudeM,
    speedMph: speedMph ?? this.speedMph,
    heading: heading ?? this.heading,
    accelX: accelX ?? this.accelX,
    accelY: accelY ?? this.accelY,
    accelZ: accelZ ?? this.accelZ,
    obd: obd.present ? obd.value : this.obd,
    obdUpdate: obdUpdate ?? this.obdUpdate,
    recordedAt: recordedAt ?? this.recordedAt,
  );
  RecordedSampleRow copyWithCompanion(RecordedSampleRowsCompanion data) {
    return RecordedSampleRow(
      id: data.id.present ? data.id.value : this.id,
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
      lapNumber: data.lapNumber.present ? data.lapNumber.value : this.lapNumber,
      elapsedS: data.elapsedS.present ? data.elapsedS.value : this.elapsedS,
      lat: data.lat.present ? data.lat.value : this.lat,
      lng: data.lng.present ? data.lng.value : this.lng,
      accuracyM: data.accuracyM.present ? data.accuracyM.value : this.accuracyM,
      altitudeM: data.altitudeM.present ? data.altitudeM.value : this.altitudeM,
      speedMph: data.speedMph.present ? data.speedMph.value : this.speedMph,
      heading: data.heading.present ? data.heading.value : this.heading,
      accelX: data.accelX.present ? data.accelX.value : this.accelX,
      accelY: data.accelY.present ? data.accelY.value : this.accelY,
      accelZ: data.accelZ.present ? data.accelZ.value : this.accelZ,
      obd: data.obd.present ? data.obd.value : this.obd,
      obdUpdate: data.obdUpdate.present ? data.obdUpdate.value : this.obdUpdate,
      recordedAt: data.recordedAt.present
          ? data.recordedAt.value
          : this.recordedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordedSampleRow(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('lapNumber: $lapNumber, ')
          ..write('elapsedS: $elapsedS, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMph: $speedMph, ')
          ..write('heading: $heading, ')
          ..write('accelX: $accelX, ')
          ..write('accelY: $accelY, ')
          ..write('accelZ: $accelZ, ')
          ..write('obd: $obd, ')
          ..write('obdUpdate: $obdUpdate, ')
          ..write('recordedAt: $recordedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    recordingId,
    lapNumber,
    elapsedS,
    lat,
    lng,
    accuracyM,
    altitudeM,
    speedMph,
    heading,
    accelX,
    accelY,
    accelZ,
    obd,
    obdUpdate,
    recordedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordedSampleRow &&
          other.id == this.id &&
          other.recordingId == this.recordingId &&
          other.lapNumber == this.lapNumber &&
          other.elapsedS == this.elapsedS &&
          other.lat == this.lat &&
          other.lng == this.lng &&
          other.accuracyM == this.accuracyM &&
          other.altitudeM == this.altitudeM &&
          other.speedMph == this.speedMph &&
          other.heading == this.heading &&
          other.accelX == this.accelX &&
          other.accelY == this.accelY &&
          other.accelZ == this.accelZ &&
          other.obd == this.obd &&
          other.obdUpdate == this.obdUpdate &&
          other.recordedAt == this.recordedAt);
}

class RecordedSampleRowsCompanion extends UpdateCompanion<RecordedSampleRow> {
  final Value<int> id;
  final Value<String> recordingId;
  final Value<int> lapNumber;
  final Value<double> elapsedS;
  final Value<double> lat;
  final Value<double> lng;
  final Value<double> accuracyM;
  final Value<double> altitudeM;
  final Value<double> speedMph;
  final Value<double> heading;
  final Value<double> accelX;
  final Value<double> accelY;
  final Value<double> accelZ;
  final Value<String?> obd;
  final Value<bool> obdUpdate;
  final Value<DateTime> recordedAt;
  const RecordedSampleRowsCompanion({
    this.id = const Value.absent(),
    this.recordingId = const Value.absent(),
    this.lapNumber = const Value.absent(),
    this.elapsedS = const Value.absent(),
    this.lat = const Value.absent(),
    this.lng = const Value.absent(),
    this.accuracyM = const Value.absent(),
    this.altitudeM = const Value.absent(),
    this.speedMph = const Value.absent(),
    this.heading = const Value.absent(),
    this.accelX = const Value.absent(),
    this.accelY = const Value.absent(),
    this.accelZ = const Value.absent(),
    this.obd = const Value.absent(),
    this.obdUpdate = const Value.absent(),
    this.recordedAt = const Value.absent(),
  });
  RecordedSampleRowsCompanion.insert({
    this.id = const Value.absent(),
    required String recordingId,
    required int lapNumber,
    required double elapsedS,
    required double lat,
    required double lng,
    this.accuracyM = const Value.absent(),
    this.altitudeM = const Value.absent(),
    this.speedMph = const Value.absent(),
    this.heading = const Value.absent(),
    this.accelX = const Value.absent(),
    this.accelY = const Value.absent(),
    this.accelZ = const Value.absent(),
    this.obd = const Value.absent(),
    this.obdUpdate = const Value.absent(),
    required DateTime recordedAt,
  }) : recordingId = Value(recordingId),
       lapNumber = Value(lapNumber),
       elapsedS = Value(elapsedS),
       lat = Value(lat),
       lng = Value(lng),
       recordedAt = Value(recordedAt);
  static Insertable<RecordedSampleRow> custom({
    Expression<int>? id,
    Expression<String>? recordingId,
    Expression<int>? lapNumber,
    Expression<double>? elapsedS,
    Expression<double>? lat,
    Expression<double>? lng,
    Expression<double>? accuracyM,
    Expression<double>? altitudeM,
    Expression<double>? speedMph,
    Expression<double>? heading,
    Expression<double>? accelX,
    Expression<double>? accelY,
    Expression<double>? accelZ,
    Expression<String>? obd,
    Expression<bool>? obdUpdate,
    Expression<int>? recordedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordingId != null) 'recording_id': recordingId,
      if (lapNumber != null) 'lap_number': lapNumber,
      if (elapsedS != null) 'elapsed_s': elapsedS,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (accuracyM != null) 'accuracy_m': accuracyM,
      if (altitudeM != null) 'altitude_m': altitudeM,
      if (speedMph != null) 'speed_mph': speedMph,
      if (heading != null) 'heading': heading,
      if (accelX != null) 'accel_x': accelX,
      if (accelY != null) 'accel_y': accelY,
      if (accelZ != null) 'accel_z': accelZ,
      if (obd != null) 'obd': obd,
      if (obdUpdate != null) 'obd_update': obdUpdate,
      if (recordedAt != null) 'recorded_at': recordedAt,
    });
  }

  RecordedSampleRowsCompanion copyWith({
    Value<int>? id,
    Value<String>? recordingId,
    Value<int>? lapNumber,
    Value<double>? elapsedS,
    Value<double>? lat,
    Value<double>? lng,
    Value<double>? accuracyM,
    Value<double>? altitudeM,
    Value<double>? speedMph,
    Value<double>? heading,
    Value<double>? accelX,
    Value<double>? accelY,
    Value<double>? accelZ,
    Value<String?>? obd,
    Value<bool>? obdUpdate,
    Value<DateTime>? recordedAt,
  }) {
    return RecordedSampleRowsCompanion(
      id: id ?? this.id,
      recordingId: recordingId ?? this.recordingId,
      lapNumber: lapNumber ?? this.lapNumber,
      elapsedS: elapsedS ?? this.elapsedS,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      accuracyM: accuracyM ?? this.accuracyM,
      altitudeM: altitudeM ?? this.altitudeM,
      speedMph: speedMph ?? this.speedMph,
      heading: heading ?? this.heading,
      accelX: accelX ?? this.accelX,
      accelY: accelY ?? this.accelY,
      accelZ: accelZ ?? this.accelZ,
      obd: obd ?? this.obd,
      obdUpdate: obdUpdate ?? this.obdUpdate,
      recordedAt: recordedAt ?? this.recordedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (recordingId.present) {
      map['recording_id'] = Variable<String>(recordingId.value);
    }
    if (lapNumber.present) {
      map['lap_number'] = Variable<int>(lapNumber.value);
    }
    if (elapsedS.present) {
      map['elapsed_s'] = Variable<double>(elapsedS.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lng.present) {
      map['lng'] = Variable<double>(lng.value);
    }
    if (accuracyM.present) {
      map['accuracy_m'] = Variable<double>(accuracyM.value);
    }
    if (altitudeM.present) {
      map['altitude_m'] = Variable<double>(altitudeM.value);
    }
    if (speedMph.present) {
      map['speed_mph'] = Variable<double>(speedMph.value);
    }
    if (heading.present) {
      map['heading'] = Variable<double>(heading.value);
    }
    if (accelX.present) {
      map['accel_x'] = Variable<double>(accelX.value);
    }
    if (accelY.present) {
      map['accel_y'] = Variable<double>(accelY.value);
    }
    if (accelZ.present) {
      map['accel_z'] = Variable<double>(accelZ.value);
    }
    if (obd.present) {
      map['obd'] = Variable<String>(obd.value);
    }
    if (obdUpdate.present) {
      map['obd_update'] = Variable<bool>(obdUpdate.value);
    }
    if (recordedAt.present) {
      map['recorded_at'] = Variable<int>(
        $RecordedSampleRowsTable.$converterrecordedAt.toSql(recordedAt.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordedSampleRowsCompanion(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('lapNumber: $lapNumber, ')
          ..write('elapsedS: $elapsedS, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMph: $speedMph, ')
          ..write('heading: $heading, ')
          ..write('accelX: $accelX, ')
          ..write('accelY: $accelY, ')
          ..write('accelZ: $accelZ, ')
          ..write('obd: $obd, ')
          ..write('obdUpdate: $obdUpdate, ')
          ..write('recordedAt: $recordedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $TrackRowsTable trackRows = $TrackRowsTable(this);
  late final $TrackConfigRowsTable trackConfigRows = $TrackConfigRowsTable(
    this,
  );
  late final $SessionRowsTable sessionRows = $SessionRowsTable(this);
  late final $SessionSummaryRowsTable sessionSummaryRows =
      $SessionSummaryRowsTable(this);
  late final $LapRowsTable lapRows = $LapRowsTable(this);
  late final $SampleRowsTable sampleRows = $SampleRowsTable(this);
  late final $RecordedSessionRowsTable recordedSessionRows =
      $RecordedSessionRowsTable(this);
  late final $RecordedLapRowsTable recordedLapRows = $RecordedLapRowsTable(
    this,
  );
  late final $RecordedSampleRowsTable recordedSampleRows =
      $RecordedSampleRowsTable(this);
  late final Index sampleSessionLapIdx = Index(
    'sample_session_lap_idx',
    'CREATE INDEX sample_session_lap_idx ON sample_rows (session_id, lap_number)',
  );
  late final Index recordedSampleRecordingLapIdx = Index(
    'recorded_sample_recording_lap_idx',
    'CREATE INDEX recorded_sample_recording_lap_idx ON recorded_sample_rows (recording_id, lap_number)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    trackRows,
    trackConfigRows,
    sessionRows,
    sessionSummaryRows,
    lapRows,
    sampleRows,
    recordedSessionRows,
    recordedLapRows,
    recordedSampleRows,
    sampleSessionLapIdx,
    recordedSampleRecordingLapIdx,
  ];
}

typedef $$TrackRowsTableCreateCompanionBuilder =
    TrackRowsCompanion Function({
      required String id,
      required String name,
      Value<String?> country,
      Value<String?> trackType,
      Value<String> types,
      Value<int?> lengthM,
      Value<double?> centerLat,
      Value<double?> centerLng,
      Value<bool> official,
      Value<DateTime?> updatedAt,
      Value<String?> userId,
      Value<int> rowid,
    });
typedef $$TrackRowsTableUpdateCompanionBuilder =
    TrackRowsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> country,
      Value<String?> trackType,
      Value<String> types,
      Value<int?> lengthM,
      Value<double?> centerLat,
      Value<double?> centerLng,
      Value<bool> official,
      Value<DateTime?> updatedAt,
      Value<String?> userId,
      Value<int> rowid,
    });

final class $$TrackRowsTableReferences
    extends BaseReferences<_$AppDatabase, $TrackRowsTable, TrackRow> {
  $$TrackRowsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TrackConfigRowsTable, List<TrackConfigRow>>
  _trackConfigRowsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.trackConfigRows,
    aliasName: 'track_rows__id__track_config_rows__track_id',
  );

  $$TrackConfigRowsTableProcessedTableManager get trackConfigRowsRefs {
    final manager = $$TrackConfigRowsTableTableManager(
      $_db,
      $_db.trackConfigRows,
    ).filter((f) => f.trackId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _trackConfigRowsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TrackRowsTableFilterComposer
    extends Composer<_$AppDatabase, $TrackRowsTable> {
  $$TrackRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get country => $composableBuilder(
    column: $table.country,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackType => $composableBuilder(
    column: $table.trackType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get types => $composableBuilder(
    column: $table.types,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lengthM => $composableBuilder(
    column: $table.lengthM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get centerLat => $composableBuilder(
    column: $table.centerLat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get centerLng => $composableBuilder(
    column: $table.centerLng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get official => $composableBuilder(
    column: $table.official,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> trackConfigRowsRefs(
    Expression<bool> Function($$TrackConfigRowsTableFilterComposer f) f,
  ) {
    final $$TrackConfigRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.trackConfigRows,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackConfigRowsTableFilterComposer(
            $db: $db,
            $table: $db.trackConfigRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TrackRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackRowsTable> {
  $$TrackRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get country => $composableBuilder(
    column: $table.country,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackType => $composableBuilder(
    column: $table.trackType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get types => $composableBuilder(
    column: $table.types,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lengthM => $composableBuilder(
    column: $table.lengthM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get centerLat => $composableBuilder(
    column: $table.centerLat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get centerLng => $composableBuilder(
    column: $table.centerLng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get official => $composableBuilder(
    column: $table.official,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TrackRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackRowsTable> {
  $$TrackRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get country =>
      $composableBuilder(column: $table.country, builder: (column) => column);

  GeneratedColumn<String> get trackType =>
      $composableBuilder(column: $table.trackType, builder: (column) => column);

  GeneratedColumn<String> get types =>
      $composableBuilder(column: $table.types, builder: (column) => column);

  GeneratedColumn<int> get lengthM =>
      $composableBuilder(column: $table.lengthM, builder: (column) => column);

  GeneratedColumn<double> get centerLat =>
      $composableBuilder(column: $table.centerLat, builder: (column) => column);

  GeneratedColumn<double> get centerLng =>
      $composableBuilder(column: $table.centerLng, builder: (column) => column);

  GeneratedColumn<bool> get official =>
      $composableBuilder(column: $table.official, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  Expression<T> trackConfigRowsRefs<T extends Object>(
    Expression<T> Function($$TrackConfigRowsTableAnnotationComposer a) f,
  ) {
    final $$TrackConfigRowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.trackConfigRows,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackConfigRowsTableAnnotationComposer(
            $db: $db,
            $table: $db.trackConfigRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TrackRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackRowsTable,
          TrackRow,
          $$TrackRowsTableFilterComposer,
          $$TrackRowsTableOrderingComposer,
          $$TrackRowsTableAnnotationComposer,
          $$TrackRowsTableCreateCompanionBuilder,
          $$TrackRowsTableUpdateCompanionBuilder,
          (TrackRow, $$TrackRowsTableReferences),
          TrackRow,
          PrefetchHooks Function({bool trackConfigRowsRefs})
        > {
  $$TrackRowsTableTableManager(_$AppDatabase db, $TrackRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> country = const Value.absent(),
                Value<String?> trackType = const Value.absent(),
                Value<String> types = const Value.absent(),
                Value<int?> lengthM = const Value.absent(),
                Value<double?> centerLat = const Value.absent(),
                Value<double?> centerLng = const Value.absent(),
                Value<bool> official = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<String?> userId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackRowsCompanion(
                id: id,
                name: name,
                country: country,
                trackType: trackType,
                types: types,
                lengthM: lengthM,
                centerLat: centerLat,
                centerLng: centerLng,
                official: official,
                updatedAt: updatedAt,
                userId: userId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> country = const Value.absent(),
                Value<String?> trackType = const Value.absent(),
                Value<String> types = const Value.absent(),
                Value<int?> lengthM = const Value.absent(),
                Value<double?> centerLat = const Value.absent(),
                Value<double?> centerLng = const Value.absent(),
                Value<bool> official = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<String?> userId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackRowsCompanion.insert(
                id: id,
                name: name,
                country: country,
                trackType: trackType,
                types: types,
                lengthM: lengthM,
                centerLat: centerLat,
                centerLng: centerLng,
                official: official,
                updatedAt: updatedAt,
                userId: userId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$TrackRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackConfigRowsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (trackConfigRowsRefs) db.trackConfigRows,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (trackConfigRowsRefs)
                    await $_getPrefetchedData<
                      TrackRow,
                      $TrackRowsTable,
                      TrackConfigRow
                    >(
                      currentTable: table,
                      referencedTable: $$TrackRowsTableReferences
                          ._trackConfigRowsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$TrackRowsTableReferences(
                            db,
                            table,
                            p0,
                          ).trackConfigRowsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.trackId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$TrackRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackRowsTable,
      TrackRow,
      $$TrackRowsTableFilterComposer,
      $$TrackRowsTableOrderingComposer,
      $$TrackRowsTableAnnotationComposer,
      $$TrackRowsTableCreateCompanionBuilder,
      $$TrackRowsTableUpdateCompanionBuilder,
      (TrackRow, $$TrackRowsTableReferences),
      TrackRow,
      PrefetchHooks Function({bool trackConfigRowsRefs})
    >;
typedef $$TrackConfigRowsTableCreateCompanionBuilder =
    TrackConfigRowsCompanion Function({
      required String id,
      required String trackId,
      required String name,
      Value<bool> isDefault,
      Value<bool> official,
      Value<String?> createdBy,
      Value<bool> hasSessions,
      Value<double?> lengthM,
      Value<String?> direction,
      Value<String?> startLine,
      Value<String?> finishLine,
      Value<String?> splitLines,
      Value<String?> corners,
      Value<String?> sampleDrivingLine,
      Value<int> rowid,
    });
typedef $$TrackConfigRowsTableUpdateCompanionBuilder =
    TrackConfigRowsCompanion Function({
      Value<String> id,
      Value<String> trackId,
      Value<String> name,
      Value<bool> isDefault,
      Value<bool> official,
      Value<String?> createdBy,
      Value<bool> hasSessions,
      Value<double?> lengthM,
      Value<String?> direction,
      Value<String?> startLine,
      Value<String?> finishLine,
      Value<String?> splitLines,
      Value<String?> corners,
      Value<String?> sampleDrivingLine,
      Value<int> rowid,
    });

final class $$TrackConfigRowsTableReferences
    extends
        BaseReferences<_$AppDatabase, $TrackConfigRowsTable, TrackConfigRow> {
  $$TrackConfigRowsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $TrackRowsTable _trackIdTable(_$AppDatabase db) =>
      db.trackRows.createAlias('track_config_rows__track_id__track_rows__id');

  $$TrackRowsTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TrackRowsTableTableManager(
      $_db,
      $_db.trackRows,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TrackConfigRowsTableFilterComposer
    extends Composer<_$AppDatabase, $TrackConfigRowsTable> {
  $$TrackConfigRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get official => $composableBuilder(
    column: $table.official,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hasSessions => $composableBuilder(
    column: $table.hasSessions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lengthM => $composableBuilder(
    column: $table.lengthM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startLine => $composableBuilder(
    column: $table.startLine,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get finishLine => $composableBuilder(
    column: $table.finishLine,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get splitLines => $composableBuilder(
    column: $table.splitLines,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get corners => $composableBuilder(
    column: $table.corners,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sampleDrivingLine => $composableBuilder(
    column: $table.sampleDrivingLine,
    builder: (column) => ColumnFilters(column),
  );

  $$TrackRowsTableFilterComposer get trackId {
    final $$TrackRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.trackRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackRowsTableFilterComposer(
            $db: $db,
            $table: $db.trackRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackConfigRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackConfigRowsTable> {
  $$TrackConfigRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get official => $composableBuilder(
    column: $table.official,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hasSessions => $composableBuilder(
    column: $table.hasSessions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lengthM => $composableBuilder(
    column: $table.lengthM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startLine => $composableBuilder(
    column: $table.startLine,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get finishLine => $composableBuilder(
    column: $table.finishLine,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get splitLines => $composableBuilder(
    column: $table.splitLines,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get corners => $composableBuilder(
    column: $table.corners,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sampleDrivingLine => $composableBuilder(
    column: $table.sampleDrivingLine,
    builder: (column) => ColumnOrderings(column),
  );

  $$TrackRowsTableOrderingComposer get trackId {
    final $$TrackRowsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.trackRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackRowsTableOrderingComposer(
            $db: $db,
            $table: $db.trackRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackConfigRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackConfigRowsTable> {
  $$TrackConfigRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<bool> get official =>
      $composableBuilder(column: $table.official, builder: (column) => column);

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<bool> get hasSessions => $composableBuilder(
    column: $table.hasSessions,
    builder: (column) => column,
  );

  GeneratedColumn<double> get lengthM =>
      $composableBuilder(column: $table.lengthM, builder: (column) => column);

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<String> get startLine =>
      $composableBuilder(column: $table.startLine, builder: (column) => column);

  GeneratedColumn<String> get finishLine => $composableBuilder(
    column: $table.finishLine,
    builder: (column) => column,
  );

  GeneratedColumn<String> get splitLines => $composableBuilder(
    column: $table.splitLines,
    builder: (column) => column,
  );

  GeneratedColumn<String> get corners =>
      $composableBuilder(column: $table.corners, builder: (column) => column);

  GeneratedColumn<String> get sampleDrivingLine => $composableBuilder(
    column: $table.sampleDrivingLine,
    builder: (column) => column,
  );

  $$TrackRowsTableAnnotationComposer get trackId {
    final $$TrackRowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.trackRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackRowsTableAnnotationComposer(
            $db: $db,
            $table: $db.trackRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackConfigRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackConfigRowsTable,
          TrackConfigRow,
          $$TrackConfigRowsTableFilterComposer,
          $$TrackConfigRowsTableOrderingComposer,
          $$TrackConfigRowsTableAnnotationComposer,
          $$TrackConfigRowsTableCreateCompanionBuilder,
          $$TrackConfigRowsTableUpdateCompanionBuilder,
          (TrackConfigRow, $$TrackConfigRowsTableReferences),
          TrackConfigRow,
          PrefetchHooks Function({bool trackId})
        > {
  $$TrackConfigRowsTableTableManager(
    _$AppDatabase db,
    $TrackConfigRowsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackConfigRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackConfigRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackConfigRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<bool> official = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<bool> hasSessions = const Value.absent(),
                Value<double?> lengthM = const Value.absent(),
                Value<String?> direction = const Value.absent(),
                Value<String?> startLine = const Value.absent(),
                Value<String?> finishLine = const Value.absent(),
                Value<String?> splitLines = const Value.absent(),
                Value<String?> corners = const Value.absent(),
                Value<String?> sampleDrivingLine = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackConfigRowsCompanion(
                id: id,
                trackId: trackId,
                name: name,
                isDefault: isDefault,
                official: official,
                createdBy: createdBy,
                hasSessions: hasSessions,
                lengthM: lengthM,
                direction: direction,
                startLine: startLine,
                finishLine: finishLine,
                splitLines: splitLines,
                corners: corners,
                sampleDrivingLine: sampleDrivingLine,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String trackId,
                required String name,
                Value<bool> isDefault = const Value.absent(),
                Value<bool> official = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<bool> hasSessions = const Value.absent(),
                Value<double?> lengthM = const Value.absent(),
                Value<String?> direction = const Value.absent(),
                Value<String?> startLine = const Value.absent(),
                Value<String?> finishLine = const Value.absent(),
                Value<String?> splitLines = const Value.absent(),
                Value<String?> corners = const Value.absent(),
                Value<String?> sampleDrivingLine = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackConfigRowsCompanion.insert(
                id: id,
                trackId: trackId,
                name: name,
                isDefault: isDefault,
                official: official,
                createdBy: createdBy,
                hasSessions: hasSessions,
                lengthM: lengthM,
                direction: direction,
                startLine: startLine,
                finishLine: finishLine,
                splitLines: splitLines,
                corners: corners,
                sampleDrivingLine: sampleDrivingLine,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$TrackConfigRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.trackId,
                                referencedTable:
                                    $$TrackConfigRowsTableReferences
                                        ._trackIdTable(db),
                                referencedColumn:
                                    $$TrackConfigRowsTableReferences
                                        ._trackIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$TrackConfigRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackConfigRowsTable,
      TrackConfigRow,
      $$TrackConfigRowsTableFilterComposer,
      $$TrackConfigRowsTableOrderingComposer,
      $$TrackConfigRowsTableAnnotationComposer,
      $$TrackConfigRowsTableCreateCompanionBuilder,
      $$TrackConfigRowsTableUpdateCompanionBuilder,
      (TrackConfigRow, $$TrackConfigRowsTableReferences),
      TrackConfigRow,
      PrefetchHooks Function({bool trackId})
    >;
typedef $$SessionRowsTableCreateCompanionBuilder =
    SessionRowsCompanion Function({
      required String id,
      required String userId,
      Value<String?> trackConfigId,
      Value<String?> status,
      Value<String?> sessionType,
      Value<bool> isPersonalBest,
      Value<String?> summaryStatus,
      Value<int?> summaryAttempts,
      Value<DateTime?> startedAt,
      Value<DateTime?> endedAt,
      Value<DateTime?> createdAt,
      Value<DateTime?> updatedAt,
      Value<int> rowid,
    });
typedef $$SessionRowsTableUpdateCompanionBuilder =
    SessionRowsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String?> trackConfigId,
      Value<String?> status,
      Value<String?> sessionType,
      Value<bool> isPersonalBest,
      Value<String?> summaryStatus,
      Value<int?> summaryAttempts,
      Value<DateTime?> startedAt,
      Value<DateTime?> endedAt,
      Value<DateTime?> createdAt,
      Value<DateTime?> updatedAt,
      Value<int> rowid,
    });

final class $$SessionRowsTableReferences
    extends BaseReferences<_$AppDatabase, $SessionRowsTable, SessionRow> {
  $$SessionRowsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SessionSummaryRowsTable, List<SessionSummaryRow>>
  _sessionSummaryRowsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.sessionSummaryRows,
        aliasName: 'session_rows__id__session_summary_rows__session_id',
      );

  $$SessionSummaryRowsTableProcessedTableManager get sessionSummaryRowsRefs {
    final manager = $$SessionSummaryRowsTableTableManager(
      $_db,
      $_db.sessionSummaryRows,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _sessionSummaryRowsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$LapRowsTable, List<LapRow>> _lapRowsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.lapRows,
    aliasName: 'session_rows__id__lap_rows__session_id',
  );

  $$LapRowsTableProcessedTableManager get lapRowsRefs {
    final manager = $$LapRowsTableTableManager(
      $_db,
      $_db.lapRows,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_lapRowsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SampleRowsTable, List<SampleRow>>
  _sampleRowsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.sampleRows,
    aliasName: 'session_rows__id__sample_rows__session_id',
  );

  $$SampleRowsTableProcessedTableManager get sampleRowsRefs {
    final manager = $$SampleRowsTableTableManager(
      $_db,
      $_db.sampleRows,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_sampleRowsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SessionRowsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionRowsTable> {
  $$SessionRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackConfigId => $composableBuilder(
    column: $table.trackConfigId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPersonalBest => $composableBuilder(
    column: $table.isPersonalBest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summaryStatus => $composableBuilder(
    column: $table.summaryStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get summaryAttempts => $composableBuilder(
    column: $table.summaryAttempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> sessionSummaryRowsRefs(
    Expression<bool> Function($$SessionSummaryRowsTableFilterComposer f) f,
  ) {
    final $$SessionSummaryRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sessionSummaryRows,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionSummaryRowsTableFilterComposer(
            $db: $db,
            $table: $db.sessionSummaryRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> lapRowsRefs(
    Expression<bool> Function($$LapRowsTableFilterComposer f) f,
  ) {
    final $$LapRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.lapRows,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LapRowsTableFilterComposer(
            $db: $db,
            $table: $db.lapRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> sampleRowsRefs(
    Expression<bool> Function($$SampleRowsTableFilterComposer f) f,
  ) {
    final $$SampleRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sampleRows,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SampleRowsTableFilterComposer(
            $db: $db,
            $table: $db.sampleRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionRowsTable> {
  $$SessionRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackConfigId => $composableBuilder(
    column: $table.trackConfigId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPersonalBest => $composableBuilder(
    column: $table.isPersonalBest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summaryStatus => $composableBuilder(
    column: $table.summaryStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get summaryAttempts => $composableBuilder(
    column: $table.summaryAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionRowsTable> {
  $$SessionRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get trackConfigId => $composableBuilder(
    column: $table.trackConfigId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isPersonalBest => $composableBuilder(
    column: $table.isPersonalBest,
    builder: (column) => column,
  );

  GeneratedColumn<String> get summaryStatus => $composableBuilder(
    column: $table.summaryStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get summaryAttempts => $composableBuilder(
    column: $table.summaryAttempts,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> sessionSummaryRowsRefs<T extends Object>(
    Expression<T> Function($$SessionSummaryRowsTableAnnotationComposer a) f,
  ) {
    final $$SessionSummaryRowsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.sessionSummaryRows,
          getReferencedColumn: (t) => t.sessionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SessionSummaryRowsTableAnnotationComposer(
                $db: $db,
                $table: $db.sessionSummaryRows,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> lapRowsRefs<T extends Object>(
    Expression<T> Function($$LapRowsTableAnnotationComposer a) f,
  ) {
    final $$LapRowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.lapRows,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LapRowsTableAnnotationComposer(
            $db: $db,
            $table: $db.lapRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> sampleRowsRefs<T extends Object>(
    Expression<T> Function($$SampleRowsTableAnnotationComposer a) f,
  ) {
    final $$SampleRowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sampleRows,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SampleRowsTableAnnotationComposer(
            $db: $db,
            $table: $db.sampleRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionRowsTable,
          SessionRow,
          $$SessionRowsTableFilterComposer,
          $$SessionRowsTableOrderingComposer,
          $$SessionRowsTableAnnotationComposer,
          $$SessionRowsTableCreateCompanionBuilder,
          $$SessionRowsTableUpdateCompanionBuilder,
          (SessionRow, $$SessionRowsTableReferences),
          SessionRow,
          PrefetchHooks Function({
            bool sessionSummaryRowsRefs,
            bool lapRowsRefs,
            bool sampleRowsRefs,
          })
        > {
  $$SessionRowsTableTableManager(_$AppDatabase db, $SessionRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String?> trackConfigId = const Value.absent(),
                Value<String?> status = const Value.absent(),
                Value<String?> sessionType = const Value.absent(),
                Value<bool> isPersonalBest = const Value.absent(),
                Value<String?> summaryStatus = const Value.absent(),
                Value<int?> summaryAttempts = const Value.absent(),
                Value<DateTime?> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<DateTime?> createdAt = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionRowsCompanion(
                id: id,
                userId: userId,
                trackConfigId: trackConfigId,
                status: status,
                sessionType: sessionType,
                isPersonalBest: isPersonalBest,
                summaryStatus: summaryStatus,
                summaryAttempts: summaryAttempts,
                startedAt: startedAt,
                endedAt: endedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                Value<String?> trackConfigId = const Value.absent(),
                Value<String?> status = const Value.absent(),
                Value<String?> sessionType = const Value.absent(),
                Value<bool> isPersonalBest = const Value.absent(),
                Value<String?> summaryStatus = const Value.absent(),
                Value<int?> summaryAttempts = const Value.absent(),
                Value<DateTime?> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<DateTime?> createdAt = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionRowsCompanion.insert(
                id: id,
                userId: userId,
                trackConfigId: trackConfigId,
                status: status,
                sessionType: sessionType,
                isPersonalBest: isPersonalBest,
                summaryStatus: summaryStatus,
                summaryAttempts: summaryAttempts,
                startedAt: startedAt,
                endedAt: endedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SessionRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                sessionSummaryRowsRefs = false,
                lapRowsRefs = false,
                sampleRowsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (sessionSummaryRowsRefs) db.sessionSummaryRows,
                    if (lapRowsRefs) db.lapRows,
                    if (sampleRowsRefs) db.sampleRows,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (sessionSummaryRowsRefs)
                        await $_getPrefetchedData<
                          SessionRow,
                          $SessionRowsTable,
                          SessionSummaryRow
                        >(
                          currentTable: table,
                          referencedTable: $$SessionRowsTableReferences
                              ._sessionSummaryRowsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionRowsTableReferences(
                                db,
                                table,
                                p0,
                              ).sessionSummaryRowsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (lapRowsRefs)
                        await $_getPrefetchedData<
                          SessionRow,
                          $SessionRowsTable,
                          LapRow
                        >(
                          currentTable: table,
                          referencedTable: $$SessionRowsTableReferences
                              ._lapRowsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionRowsTableReferences(
                                db,
                                table,
                                p0,
                              ).lapRowsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (sampleRowsRefs)
                        await $_getPrefetchedData<
                          SessionRow,
                          $SessionRowsTable,
                          SampleRow
                        >(
                          currentTable: table,
                          referencedTable: $$SessionRowsTableReferences
                              ._sampleRowsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionRowsTableReferences(
                                db,
                                table,
                                p0,
                              ).sampleRowsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SessionRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionRowsTable,
      SessionRow,
      $$SessionRowsTableFilterComposer,
      $$SessionRowsTableOrderingComposer,
      $$SessionRowsTableAnnotationComposer,
      $$SessionRowsTableCreateCompanionBuilder,
      $$SessionRowsTableUpdateCompanionBuilder,
      (SessionRow, $$SessionRowsTableReferences),
      SessionRow,
      PrefetchHooks Function({
        bool sessionSummaryRowsRefs,
        bool lapRowsRefs,
        bool sampleRowsRefs,
      })
    >;
typedef $$SessionSummaryRowsTableCreateCompanionBuilder =
    SessionSummaryRowsCompanion Function({
      Value<String?> id,
      required String sessionId,
      Value<bool> detailed,
      Value<int?> bestLapMs,
      Value<int?> avgLapMs,
      Value<int?> lapCount,
      Value<int?> totalTimeMs,
      Value<double?> topSpeedMph,
      Value<double?> topAccelG,
      Value<double?> totalDistanceM,
      Value<int?> durationMs,
      Value<double?> avgSpeedMph,
      Value<double?> maxLatG,
      Value<double?> maxLongG,
      Value<double?> peakG,
      Value<int?> scoreVersion,
      Value<double?> scorePace,
      Value<double?> scoreConsistency,
      Value<double?> scoreControl,
      Value<double?> scoreExecution,
      Value<double?> controlGripScore,
      Value<double?> controlSmoothScore,
      Value<double?> scoreImprovement,
      Value<double?> scoreOverall,
      Value<double?> scoreConfidence,
      Value<String?> scoreReasons,
      Value<int?> paceReferenceMs,
      Value<String?> paceReferenceSource,
      Value<int?> theoreticalBestMs,
      Value<int?> cleanLapCount,
      Value<int?> segmentCount,
      Value<String?> segmentSource,
      Value<int?> cornerCount,
      Value<String?> traceChannels,
      Value<DateTime?> computedAt,
      Value<int> rowid,
    });
typedef $$SessionSummaryRowsTableUpdateCompanionBuilder =
    SessionSummaryRowsCompanion Function({
      Value<String?> id,
      Value<String> sessionId,
      Value<bool> detailed,
      Value<int?> bestLapMs,
      Value<int?> avgLapMs,
      Value<int?> lapCount,
      Value<int?> totalTimeMs,
      Value<double?> topSpeedMph,
      Value<double?> topAccelG,
      Value<double?> totalDistanceM,
      Value<int?> durationMs,
      Value<double?> avgSpeedMph,
      Value<double?> maxLatG,
      Value<double?> maxLongG,
      Value<double?> peakG,
      Value<int?> scoreVersion,
      Value<double?> scorePace,
      Value<double?> scoreConsistency,
      Value<double?> scoreControl,
      Value<double?> scoreExecution,
      Value<double?> controlGripScore,
      Value<double?> controlSmoothScore,
      Value<double?> scoreImprovement,
      Value<double?> scoreOverall,
      Value<double?> scoreConfidence,
      Value<String?> scoreReasons,
      Value<int?> paceReferenceMs,
      Value<String?> paceReferenceSource,
      Value<int?> theoreticalBestMs,
      Value<int?> cleanLapCount,
      Value<int?> segmentCount,
      Value<String?> segmentSource,
      Value<int?> cornerCount,
      Value<String?> traceChannels,
      Value<DateTime?> computedAt,
      Value<int> rowid,
    });

final class $$SessionSummaryRowsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $SessionSummaryRowsTable,
          SessionSummaryRow
        > {
  $$SessionSummaryRowsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SessionRowsTable _sessionIdTable(_$AppDatabase db) => db.sessionRows
      .createAlias('session_summary_rows__session_id__session_rows__id');

  $$SessionRowsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<String>('session_id')!;

    final manager = $$SessionRowsTableTableManager(
      $_db,
      $_db.sessionRows,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SessionSummaryRowsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionSummaryRowsTable> {
  $$SessionSummaryRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get detailed => $composableBuilder(
    column: $table.detailed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bestLapMs => $composableBuilder(
    column: $table.bestLapMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get avgLapMs => $composableBuilder(
    column: $table.avgLapMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lapCount => $composableBuilder(
    column: $table.lapCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalTimeMs => $composableBuilder(
    column: $table.totalTimeMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get topSpeedMph => $composableBuilder(
    column: $table.topSpeedMph,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get topAccelG => $composableBuilder(
    column: $table.topAccelG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get avgSpeedMph => $composableBuilder(
    column: $table.avgSpeedMph,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maxLatG => $composableBuilder(
    column: $table.maxLatG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maxLongG => $composableBuilder(
    column: $table.maxLongG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get peakG => $composableBuilder(
    column: $table.peakG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scoreVersion => $composableBuilder(
    column: $table.scoreVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scorePace => $composableBuilder(
    column: $table.scorePace,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scoreConsistency => $composableBuilder(
    column: $table.scoreConsistency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scoreControl => $composableBuilder(
    column: $table.scoreControl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scoreExecution => $composableBuilder(
    column: $table.scoreExecution,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get controlGripScore => $composableBuilder(
    column: $table.controlGripScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get controlSmoothScore => $composableBuilder(
    column: $table.controlSmoothScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scoreImprovement => $composableBuilder(
    column: $table.scoreImprovement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scoreOverall => $composableBuilder(
    column: $table.scoreOverall,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scoreConfidence => $composableBuilder(
    column: $table.scoreConfidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scoreReasons => $composableBuilder(
    column: $table.scoreReasons,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paceReferenceMs => $composableBuilder(
    column: $table.paceReferenceMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paceReferenceSource => $composableBuilder(
    column: $table.paceReferenceSource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get theoreticalBestMs => $composableBuilder(
    column: $table.theoreticalBestMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cleanLapCount => $composableBuilder(
    column: $table.cleanLapCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get segmentCount => $composableBuilder(
    column: $table.segmentCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get segmentSource => $composableBuilder(
    column: $table.segmentSource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cornerCount => $composableBuilder(
    column: $table.cornerCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get traceChannels => $composableBuilder(
    column: $table.traceChannels,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get computedAt => $composableBuilder(
    column: $table.computedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SessionRowsTableFilterComposer get sessionId {
    final $$SessionRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableFilterComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SessionSummaryRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionSummaryRowsTable> {
  $$SessionSummaryRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get detailed => $composableBuilder(
    column: $table.detailed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bestLapMs => $composableBuilder(
    column: $table.bestLapMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get avgLapMs => $composableBuilder(
    column: $table.avgLapMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lapCount => $composableBuilder(
    column: $table.lapCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalTimeMs => $composableBuilder(
    column: $table.totalTimeMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get topSpeedMph => $composableBuilder(
    column: $table.topSpeedMph,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get topAccelG => $composableBuilder(
    column: $table.topAccelG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get avgSpeedMph => $composableBuilder(
    column: $table.avgSpeedMph,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maxLatG => $composableBuilder(
    column: $table.maxLatG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maxLongG => $composableBuilder(
    column: $table.maxLongG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get peakG => $composableBuilder(
    column: $table.peakG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scoreVersion => $composableBuilder(
    column: $table.scoreVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scorePace => $composableBuilder(
    column: $table.scorePace,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scoreConsistency => $composableBuilder(
    column: $table.scoreConsistency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scoreControl => $composableBuilder(
    column: $table.scoreControl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scoreExecution => $composableBuilder(
    column: $table.scoreExecution,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get controlGripScore => $composableBuilder(
    column: $table.controlGripScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get controlSmoothScore => $composableBuilder(
    column: $table.controlSmoothScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scoreImprovement => $composableBuilder(
    column: $table.scoreImprovement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scoreOverall => $composableBuilder(
    column: $table.scoreOverall,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scoreConfidence => $composableBuilder(
    column: $table.scoreConfidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scoreReasons => $composableBuilder(
    column: $table.scoreReasons,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paceReferenceMs => $composableBuilder(
    column: $table.paceReferenceMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paceReferenceSource => $composableBuilder(
    column: $table.paceReferenceSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get theoreticalBestMs => $composableBuilder(
    column: $table.theoreticalBestMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cleanLapCount => $composableBuilder(
    column: $table.cleanLapCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get segmentCount => $composableBuilder(
    column: $table.segmentCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get segmentSource => $composableBuilder(
    column: $table.segmentSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cornerCount => $composableBuilder(
    column: $table.cornerCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get traceChannels => $composableBuilder(
    column: $table.traceChannels,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get computedAt => $composableBuilder(
    column: $table.computedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionRowsTableOrderingComposer get sessionId {
    final $$SessionRowsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableOrderingComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SessionSummaryRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionSummaryRowsTable> {
  $$SessionSummaryRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get detailed =>
      $composableBuilder(column: $table.detailed, builder: (column) => column);

  GeneratedColumn<int> get bestLapMs =>
      $composableBuilder(column: $table.bestLapMs, builder: (column) => column);

  GeneratedColumn<int> get avgLapMs =>
      $composableBuilder(column: $table.avgLapMs, builder: (column) => column);

  GeneratedColumn<int> get lapCount =>
      $composableBuilder(column: $table.lapCount, builder: (column) => column);

  GeneratedColumn<int> get totalTimeMs => $composableBuilder(
    column: $table.totalTimeMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get topSpeedMph => $composableBuilder(
    column: $table.topSpeedMph,
    builder: (column) => column,
  );

  GeneratedColumn<double> get topAccelG =>
      $composableBuilder(column: $table.topAccelG, builder: (column) => column);

  GeneratedColumn<double> get totalDistanceM => $composableBuilder(
    column: $table.totalDistanceM,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get avgSpeedMph => $composableBuilder(
    column: $table.avgSpeedMph,
    builder: (column) => column,
  );

  GeneratedColumn<double> get maxLatG =>
      $composableBuilder(column: $table.maxLatG, builder: (column) => column);

  GeneratedColumn<double> get maxLongG =>
      $composableBuilder(column: $table.maxLongG, builder: (column) => column);

  GeneratedColumn<double> get peakG =>
      $composableBuilder(column: $table.peakG, builder: (column) => column);

  GeneratedColumn<int> get scoreVersion => $composableBuilder(
    column: $table.scoreVersion,
    builder: (column) => column,
  );

  GeneratedColumn<double> get scorePace =>
      $composableBuilder(column: $table.scorePace, builder: (column) => column);

  GeneratedColumn<double> get scoreConsistency => $composableBuilder(
    column: $table.scoreConsistency,
    builder: (column) => column,
  );

  GeneratedColumn<double> get scoreControl => $composableBuilder(
    column: $table.scoreControl,
    builder: (column) => column,
  );

  GeneratedColumn<double> get scoreExecution => $composableBuilder(
    column: $table.scoreExecution,
    builder: (column) => column,
  );

  GeneratedColumn<double> get controlGripScore => $composableBuilder(
    column: $table.controlGripScore,
    builder: (column) => column,
  );

  GeneratedColumn<double> get controlSmoothScore => $composableBuilder(
    column: $table.controlSmoothScore,
    builder: (column) => column,
  );

  GeneratedColumn<double> get scoreImprovement => $composableBuilder(
    column: $table.scoreImprovement,
    builder: (column) => column,
  );

  GeneratedColumn<double> get scoreOverall => $composableBuilder(
    column: $table.scoreOverall,
    builder: (column) => column,
  );

  GeneratedColumn<double> get scoreConfidence => $composableBuilder(
    column: $table.scoreConfidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scoreReasons => $composableBuilder(
    column: $table.scoreReasons,
    builder: (column) => column,
  );

  GeneratedColumn<int> get paceReferenceMs => $composableBuilder(
    column: $table.paceReferenceMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get paceReferenceSource => $composableBuilder(
    column: $table.paceReferenceSource,
    builder: (column) => column,
  );

  GeneratedColumn<int> get theoreticalBestMs => $composableBuilder(
    column: $table.theoreticalBestMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cleanLapCount => $composableBuilder(
    column: $table.cleanLapCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get segmentCount => $composableBuilder(
    column: $table.segmentCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get segmentSource => $composableBuilder(
    column: $table.segmentSource,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cornerCount => $composableBuilder(
    column: $table.cornerCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get traceChannels => $composableBuilder(
    column: $table.traceChannels,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get computedAt => $composableBuilder(
    column: $table.computedAt,
    builder: (column) => column,
  );

  $$SessionRowsTableAnnotationComposer get sessionId {
    final $$SessionRowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SessionSummaryRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionSummaryRowsTable,
          SessionSummaryRow,
          $$SessionSummaryRowsTableFilterComposer,
          $$SessionSummaryRowsTableOrderingComposer,
          $$SessionSummaryRowsTableAnnotationComposer,
          $$SessionSummaryRowsTableCreateCompanionBuilder,
          $$SessionSummaryRowsTableUpdateCompanionBuilder,
          (SessionSummaryRow, $$SessionSummaryRowsTableReferences),
          SessionSummaryRow,
          PrefetchHooks Function({bool sessionId})
        > {
  $$SessionSummaryRowsTableTableManager(
    _$AppDatabase db,
    $SessionSummaryRowsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionSummaryRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionSummaryRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionSummaryRowsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String?> id = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<bool> detailed = const Value.absent(),
                Value<int?> bestLapMs = const Value.absent(),
                Value<int?> avgLapMs = const Value.absent(),
                Value<int?> lapCount = const Value.absent(),
                Value<int?> totalTimeMs = const Value.absent(),
                Value<double?> topSpeedMph = const Value.absent(),
                Value<double?> topAccelG = const Value.absent(),
                Value<double?> totalDistanceM = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<double?> avgSpeedMph = const Value.absent(),
                Value<double?> maxLatG = const Value.absent(),
                Value<double?> maxLongG = const Value.absent(),
                Value<double?> peakG = const Value.absent(),
                Value<int?> scoreVersion = const Value.absent(),
                Value<double?> scorePace = const Value.absent(),
                Value<double?> scoreConsistency = const Value.absent(),
                Value<double?> scoreControl = const Value.absent(),
                Value<double?> scoreExecution = const Value.absent(),
                Value<double?> controlGripScore = const Value.absent(),
                Value<double?> controlSmoothScore = const Value.absent(),
                Value<double?> scoreImprovement = const Value.absent(),
                Value<double?> scoreOverall = const Value.absent(),
                Value<double?> scoreConfidence = const Value.absent(),
                Value<String?> scoreReasons = const Value.absent(),
                Value<int?> paceReferenceMs = const Value.absent(),
                Value<String?> paceReferenceSource = const Value.absent(),
                Value<int?> theoreticalBestMs = const Value.absent(),
                Value<int?> cleanLapCount = const Value.absent(),
                Value<int?> segmentCount = const Value.absent(),
                Value<String?> segmentSource = const Value.absent(),
                Value<int?> cornerCount = const Value.absent(),
                Value<String?> traceChannels = const Value.absent(),
                Value<DateTime?> computedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionSummaryRowsCompanion(
                id: id,
                sessionId: sessionId,
                detailed: detailed,
                bestLapMs: bestLapMs,
                avgLapMs: avgLapMs,
                lapCount: lapCount,
                totalTimeMs: totalTimeMs,
                topSpeedMph: topSpeedMph,
                topAccelG: topAccelG,
                totalDistanceM: totalDistanceM,
                durationMs: durationMs,
                avgSpeedMph: avgSpeedMph,
                maxLatG: maxLatG,
                maxLongG: maxLongG,
                peakG: peakG,
                scoreVersion: scoreVersion,
                scorePace: scorePace,
                scoreConsistency: scoreConsistency,
                scoreControl: scoreControl,
                scoreExecution: scoreExecution,
                controlGripScore: controlGripScore,
                controlSmoothScore: controlSmoothScore,
                scoreImprovement: scoreImprovement,
                scoreOverall: scoreOverall,
                scoreConfidence: scoreConfidence,
                scoreReasons: scoreReasons,
                paceReferenceMs: paceReferenceMs,
                paceReferenceSource: paceReferenceSource,
                theoreticalBestMs: theoreticalBestMs,
                cleanLapCount: cleanLapCount,
                segmentCount: segmentCount,
                segmentSource: segmentSource,
                cornerCount: cornerCount,
                traceChannels: traceChannels,
                computedAt: computedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String?> id = const Value.absent(),
                required String sessionId,
                Value<bool> detailed = const Value.absent(),
                Value<int?> bestLapMs = const Value.absent(),
                Value<int?> avgLapMs = const Value.absent(),
                Value<int?> lapCount = const Value.absent(),
                Value<int?> totalTimeMs = const Value.absent(),
                Value<double?> topSpeedMph = const Value.absent(),
                Value<double?> topAccelG = const Value.absent(),
                Value<double?> totalDistanceM = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<double?> avgSpeedMph = const Value.absent(),
                Value<double?> maxLatG = const Value.absent(),
                Value<double?> maxLongG = const Value.absent(),
                Value<double?> peakG = const Value.absent(),
                Value<int?> scoreVersion = const Value.absent(),
                Value<double?> scorePace = const Value.absent(),
                Value<double?> scoreConsistency = const Value.absent(),
                Value<double?> scoreControl = const Value.absent(),
                Value<double?> scoreExecution = const Value.absent(),
                Value<double?> controlGripScore = const Value.absent(),
                Value<double?> controlSmoothScore = const Value.absent(),
                Value<double?> scoreImprovement = const Value.absent(),
                Value<double?> scoreOverall = const Value.absent(),
                Value<double?> scoreConfidence = const Value.absent(),
                Value<String?> scoreReasons = const Value.absent(),
                Value<int?> paceReferenceMs = const Value.absent(),
                Value<String?> paceReferenceSource = const Value.absent(),
                Value<int?> theoreticalBestMs = const Value.absent(),
                Value<int?> cleanLapCount = const Value.absent(),
                Value<int?> segmentCount = const Value.absent(),
                Value<String?> segmentSource = const Value.absent(),
                Value<int?> cornerCount = const Value.absent(),
                Value<String?> traceChannels = const Value.absent(),
                Value<DateTime?> computedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionSummaryRowsCompanion.insert(
                id: id,
                sessionId: sessionId,
                detailed: detailed,
                bestLapMs: bestLapMs,
                avgLapMs: avgLapMs,
                lapCount: lapCount,
                totalTimeMs: totalTimeMs,
                topSpeedMph: topSpeedMph,
                topAccelG: topAccelG,
                totalDistanceM: totalDistanceM,
                durationMs: durationMs,
                avgSpeedMph: avgSpeedMph,
                maxLatG: maxLatG,
                maxLongG: maxLongG,
                peakG: peakG,
                scoreVersion: scoreVersion,
                scorePace: scorePace,
                scoreConsistency: scoreConsistency,
                scoreControl: scoreControl,
                scoreExecution: scoreExecution,
                controlGripScore: controlGripScore,
                controlSmoothScore: controlSmoothScore,
                scoreImprovement: scoreImprovement,
                scoreOverall: scoreOverall,
                scoreConfidence: scoreConfidence,
                scoreReasons: scoreReasons,
                paceReferenceMs: paceReferenceMs,
                paceReferenceSource: paceReferenceSource,
                theoreticalBestMs: theoreticalBestMs,
                cleanLapCount: cleanLapCount,
                segmentCount: segmentCount,
                segmentSource: segmentSource,
                cornerCount: cornerCount,
                traceChannels: traceChannels,
                computedAt: computedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SessionSummaryRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (sessionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.sessionId,
                                referencedTable:
                                    $$SessionSummaryRowsTableReferences
                                        ._sessionIdTable(db),
                                referencedColumn:
                                    $$SessionSummaryRowsTableReferences
                                        ._sessionIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SessionSummaryRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionSummaryRowsTable,
      SessionSummaryRow,
      $$SessionSummaryRowsTableFilterComposer,
      $$SessionSummaryRowsTableOrderingComposer,
      $$SessionSummaryRowsTableAnnotationComposer,
      $$SessionSummaryRowsTableCreateCompanionBuilder,
      $$SessionSummaryRowsTableUpdateCompanionBuilder,
      (SessionSummaryRow, $$SessionSummaryRowsTableReferences),
      SessionSummaryRow,
      PrefetchHooks Function({bool sessionId})
    >;
typedef $$LapRowsTableCreateCompanionBuilder =
    LapRowsCompanion Function({
      required String id,
      required String sessionId,
      required int lapNumber,
      Value<String?> quality,
      Value<String?> qualityReason,
      Value<DateTime?> startedAt,
      Value<DateTime?> endedAt,
      Value<int?> durationMs,
      Value<DateTime?> createdAt,
      Value<int> rowid,
    });
typedef $$LapRowsTableUpdateCompanionBuilder =
    LapRowsCompanion Function({
      Value<String> id,
      Value<String> sessionId,
      Value<int> lapNumber,
      Value<String?> quality,
      Value<String?> qualityReason,
      Value<DateTime?> startedAt,
      Value<DateTime?> endedAt,
      Value<int?> durationMs,
      Value<DateTime?> createdAt,
      Value<int> rowid,
    });

final class $$LapRowsTableReferences
    extends BaseReferences<_$AppDatabase, $LapRowsTable, LapRow> {
  $$LapRowsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionRowsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessionRows.createAlias('lap_rows__session_id__session_rows__id');

  $$SessionRowsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<String>('session_id')!;

    final manager = $$SessionRowsTableTableManager(
      $_db,
      $_db.sessionRows,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LapRowsTableFilterComposer
    extends Composer<_$AppDatabase, $LapRowsTable> {
  $$LapRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lapNumber => $composableBuilder(
    column: $table.lapNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quality => $composableBuilder(
    column: $table.quality,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get qualityReason => $composableBuilder(
    column: $table.qualityReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get startedAt =>
      $composableBuilder(
        column: $table.startedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get endedAt =>
      $composableBuilder(
        column: $table.endedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get createdAt =>
      $composableBuilder(
        column: $table.createdAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$SessionRowsTableFilterComposer get sessionId {
    final $$SessionRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableFilterComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LapRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $LapRowsTable> {
  $$LapRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lapNumber => $composableBuilder(
    column: $table.lapNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quality => $composableBuilder(
    column: $table.quality,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get qualityReason => $composableBuilder(
    column: $table.qualityReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionRowsTableOrderingComposer get sessionId {
    final $$SessionRowsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableOrderingComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LapRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LapRowsTable> {
  $$LapRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get lapNumber =>
      $composableBuilder(column: $table.lapNumber, builder: (column) => column);

  GeneratedColumn<String> get quality =>
      $composableBuilder(column: $table.quality, builder: (column) => column);

  GeneratedColumn<String> get qualityReason => $composableBuilder(
    column: $table.qualityReason,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime?, int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime?, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$SessionRowsTableAnnotationComposer get sessionId {
    final $$SessionRowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LapRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LapRowsTable,
          LapRow,
          $$LapRowsTableFilterComposer,
          $$LapRowsTableOrderingComposer,
          $$LapRowsTableAnnotationComposer,
          $$LapRowsTableCreateCompanionBuilder,
          $$LapRowsTableUpdateCompanionBuilder,
          (LapRow, $$LapRowsTableReferences),
          LapRow,
          PrefetchHooks Function({bool sessionId})
        > {
  $$LapRowsTableTableManager(_$AppDatabase db, $LapRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LapRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LapRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LapRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<int> lapNumber = const Value.absent(),
                Value<String?> quality = const Value.absent(),
                Value<String?> qualityReason = const Value.absent(),
                Value<DateTime?> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<DateTime?> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LapRowsCompanion(
                id: id,
                sessionId: sessionId,
                lapNumber: lapNumber,
                quality: quality,
                qualityReason: qualityReason,
                startedAt: startedAt,
                endedAt: endedAt,
                durationMs: durationMs,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sessionId,
                required int lapNumber,
                Value<String?> quality = const Value.absent(),
                Value<String?> qualityReason = const Value.absent(),
                Value<DateTime?> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<DateTime?> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LapRowsCompanion.insert(
                id: id,
                sessionId: sessionId,
                lapNumber: lapNumber,
                quality: quality,
                qualityReason: qualityReason,
                startedAt: startedAt,
                endedAt: endedAt,
                durationMs: durationMs,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LapRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (sessionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.sessionId,
                                referencedTable: $$LapRowsTableReferences
                                    ._sessionIdTable(db),
                                referencedColumn: $$LapRowsTableReferences
                                    ._sessionIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$LapRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LapRowsTable,
      LapRow,
      $$LapRowsTableFilterComposer,
      $$LapRowsTableOrderingComposer,
      $$LapRowsTableAnnotationComposer,
      $$LapRowsTableCreateCompanionBuilder,
      $$LapRowsTableUpdateCompanionBuilder,
      (LapRow, $$LapRowsTableReferences),
      LapRow,
      PrefetchHooks Function({bool sessionId})
    >;
typedef $$SampleRowsTableCreateCompanionBuilder =
    SampleRowsCompanion Function({
      required String id,
      required String sessionId,
      Value<String?> lapId,
      Value<int?> lapNumber,
      required double elapsedS,
      Value<bool> gpsUpdate,
      Value<double> gpsDelaySeconds,
      Value<double> accuracyM,
      required double lat,
      required double lng,
      Value<double> altitudeM,
      Value<double> speedMph,
      Value<double> heading,
      Value<double> accelX,
      Value<double> accelY,
      Value<double> accelZ,
      Value<bool> obdUpdate,
      Value<String?> obd,
      Value<DateTime?> recordedAt,
      Value<int> rowid,
    });
typedef $$SampleRowsTableUpdateCompanionBuilder =
    SampleRowsCompanion Function({
      Value<String> id,
      Value<String> sessionId,
      Value<String?> lapId,
      Value<int?> lapNumber,
      Value<double> elapsedS,
      Value<bool> gpsUpdate,
      Value<double> gpsDelaySeconds,
      Value<double> accuracyM,
      Value<double> lat,
      Value<double> lng,
      Value<double> altitudeM,
      Value<double> speedMph,
      Value<double> heading,
      Value<double> accelX,
      Value<double> accelY,
      Value<double> accelZ,
      Value<bool> obdUpdate,
      Value<String?> obd,
      Value<DateTime?> recordedAt,
      Value<int> rowid,
    });

final class $$SampleRowsTableReferences
    extends BaseReferences<_$AppDatabase, $SampleRowsTable, SampleRow> {
  $$SampleRowsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionRowsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessionRows.createAlias('sample_rows__session_id__session_rows__id');

  $$SessionRowsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<String>('session_id')!;

    final manager = $$SessionRowsTableTableManager(
      $_db,
      $_db.sessionRows,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SampleRowsTableFilterComposer
    extends Composer<_$AppDatabase, $SampleRowsTable> {
  $$SampleRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lapId => $composableBuilder(
    column: $table.lapId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lapNumber => $composableBuilder(
    column: $table.lapNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get elapsedS => $composableBuilder(
    column: $table.elapsedS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get gpsUpdate => $composableBuilder(
    column: $table.gpsUpdate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get gpsDelaySeconds => $composableBuilder(
    column: $table.gpsDelaySeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speedMph => $composableBuilder(
    column: $table.speedMph,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get heading => $composableBuilder(
    column: $table.heading,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accelX => $composableBuilder(
    column: $table.accelX,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accelY => $composableBuilder(
    column: $table.accelY,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accelZ => $composableBuilder(
    column: $table.accelZ,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get obdUpdate => $composableBuilder(
    column: $table.obdUpdate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get obd => $composableBuilder(
    column: $table.obd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get recordedAt =>
      $composableBuilder(
        column: $table.recordedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$SessionRowsTableFilterComposer get sessionId {
    final $$SessionRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableFilterComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SampleRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $SampleRowsTable> {
  $$SampleRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lapId => $composableBuilder(
    column: $table.lapId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lapNumber => $composableBuilder(
    column: $table.lapNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get elapsedS => $composableBuilder(
    column: $table.elapsedS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get gpsUpdate => $composableBuilder(
    column: $table.gpsUpdate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get gpsDelaySeconds => $composableBuilder(
    column: $table.gpsDelaySeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speedMph => $composableBuilder(
    column: $table.speedMph,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get heading => $composableBuilder(
    column: $table.heading,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accelX => $composableBuilder(
    column: $table.accelX,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accelY => $composableBuilder(
    column: $table.accelY,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accelZ => $composableBuilder(
    column: $table.accelZ,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get obdUpdate => $composableBuilder(
    column: $table.obdUpdate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get obd => $composableBuilder(
    column: $table.obd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionRowsTableOrderingComposer get sessionId {
    final $$SessionRowsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableOrderingComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SampleRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SampleRowsTable> {
  $$SampleRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get lapId =>
      $composableBuilder(column: $table.lapId, builder: (column) => column);

  GeneratedColumn<int> get lapNumber =>
      $composableBuilder(column: $table.lapNumber, builder: (column) => column);

  GeneratedColumn<double> get elapsedS =>
      $composableBuilder(column: $table.elapsedS, builder: (column) => column);

  GeneratedColumn<bool> get gpsUpdate =>
      $composableBuilder(column: $table.gpsUpdate, builder: (column) => column);

  GeneratedColumn<double> get gpsDelaySeconds => $composableBuilder(
    column: $table.gpsDelaySeconds,
    builder: (column) => column,
  );

  GeneratedColumn<double> get accuracyM =>
      $composableBuilder(column: $table.accuracyM, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lng =>
      $composableBuilder(column: $table.lng, builder: (column) => column);

  GeneratedColumn<double> get altitudeM =>
      $composableBuilder(column: $table.altitudeM, builder: (column) => column);

  GeneratedColumn<double> get speedMph =>
      $composableBuilder(column: $table.speedMph, builder: (column) => column);

  GeneratedColumn<double> get heading =>
      $composableBuilder(column: $table.heading, builder: (column) => column);

  GeneratedColumn<double> get accelX =>
      $composableBuilder(column: $table.accelX, builder: (column) => column);

  GeneratedColumn<double> get accelY =>
      $composableBuilder(column: $table.accelY, builder: (column) => column);

  GeneratedColumn<double> get accelZ =>
      $composableBuilder(column: $table.accelZ, builder: (column) => column);

  GeneratedColumn<bool> get obdUpdate =>
      $composableBuilder(column: $table.obdUpdate, builder: (column) => column);

  GeneratedColumn<String> get obd =>
      $composableBuilder(column: $table.obd, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get recordedAt =>
      $composableBuilder(
        column: $table.recordedAt,
        builder: (column) => column,
      );

  $$SessionRowsTableAnnotationComposer get sessionId {
    final $$SessionRowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionRowsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SampleRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SampleRowsTable,
          SampleRow,
          $$SampleRowsTableFilterComposer,
          $$SampleRowsTableOrderingComposer,
          $$SampleRowsTableAnnotationComposer,
          $$SampleRowsTableCreateCompanionBuilder,
          $$SampleRowsTableUpdateCompanionBuilder,
          (SampleRow, $$SampleRowsTableReferences),
          SampleRow,
          PrefetchHooks Function({bool sessionId})
        > {
  $$SampleRowsTableTableManager(_$AppDatabase db, $SampleRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SampleRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SampleRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SampleRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String?> lapId = const Value.absent(),
                Value<int?> lapNumber = const Value.absent(),
                Value<double> elapsedS = const Value.absent(),
                Value<bool> gpsUpdate = const Value.absent(),
                Value<double> gpsDelaySeconds = const Value.absent(),
                Value<double> accuracyM = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> lng = const Value.absent(),
                Value<double> altitudeM = const Value.absent(),
                Value<double> speedMph = const Value.absent(),
                Value<double> heading = const Value.absent(),
                Value<double> accelX = const Value.absent(),
                Value<double> accelY = const Value.absent(),
                Value<double> accelZ = const Value.absent(),
                Value<bool> obdUpdate = const Value.absent(),
                Value<String?> obd = const Value.absent(),
                Value<DateTime?> recordedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SampleRowsCompanion(
                id: id,
                sessionId: sessionId,
                lapId: lapId,
                lapNumber: lapNumber,
                elapsedS: elapsedS,
                gpsUpdate: gpsUpdate,
                gpsDelaySeconds: gpsDelaySeconds,
                accuracyM: accuracyM,
                lat: lat,
                lng: lng,
                altitudeM: altitudeM,
                speedMph: speedMph,
                heading: heading,
                accelX: accelX,
                accelY: accelY,
                accelZ: accelZ,
                obdUpdate: obdUpdate,
                obd: obd,
                recordedAt: recordedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sessionId,
                Value<String?> lapId = const Value.absent(),
                Value<int?> lapNumber = const Value.absent(),
                required double elapsedS,
                Value<bool> gpsUpdate = const Value.absent(),
                Value<double> gpsDelaySeconds = const Value.absent(),
                Value<double> accuracyM = const Value.absent(),
                required double lat,
                required double lng,
                Value<double> altitudeM = const Value.absent(),
                Value<double> speedMph = const Value.absent(),
                Value<double> heading = const Value.absent(),
                Value<double> accelX = const Value.absent(),
                Value<double> accelY = const Value.absent(),
                Value<double> accelZ = const Value.absent(),
                Value<bool> obdUpdate = const Value.absent(),
                Value<String?> obd = const Value.absent(),
                Value<DateTime?> recordedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SampleRowsCompanion.insert(
                id: id,
                sessionId: sessionId,
                lapId: lapId,
                lapNumber: lapNumber,
                elapsedS: elapsedS,
                gpsUpdate: gpsUpdate,
                gpsDelaySeconds: gpsDelaySeconds,
                accuracyM: accuracyM,
                lat: lat,
                lng: lng,
                altitudeM: altitudeM,
                speedMph: speedMph,
                heading: heading,
                accelX: accelX,
                accelY: accelY,
                accelZ: accelZ,
                obdUpdate: obdUpdate,
                obd: obd,
                recordedAt: recordedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SampleRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (sessionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.sessionId,
                                referencedTable: $$SampleRowsTableReferences
                                    ._sessionIdTable(db),
                                referencedColumn: $$SampleRowsTableReferences
                                    ._sessionIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SampleRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SampleRowsTable,
      SampleRow,
      $$SampleRowsTableFilterComposer,
      $$SampleRowsTableOrderingComposer,
      $$SampleRowsTableAnnotationComposer,
      $$SampleRowsTableCreateCompanionBuilder,
      $$SampleRowsTableUpdateCompanionBuilder,
      (SampleRow, $$SampleRowsTableReferences),
      SampleRow,
      PrefetchHooks Function({bool sessionId})
    >;
typedef $$RecordedSessionRowsTableCreateCompanionBuilder =
    RecordedSessionRowsCompanion Function({
      required String id,
      Value<String?> trackConfigId,
      Value<String> sessionType,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      required String uploadState,
      Value<String?> remoteSessionId,
      Value<String?> failureMessage,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$RecordedSessionRowsTableUpdateCompanionBuilder =
    RecordedSessionRowsCompanion Function({
      Value<String> id,
      Value<String?> trackConfigId,
      Value<String> sessionType,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<String> uploadState,
      Value<String?> remoteSessionId,
      Value<String?> failureMessage,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$RecordedSessionRowsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $RecordedSessionRowsTable,
          RecordedSessionRow
        > {
  $$RecordedSessionRowsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$RecordedLapRowsTable, List<RecordedLapRow>>
  _recordedLapRowsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.recordedLapRows,
    aliasName: 'recorded_session_rows__id__recorded_lap_rows__recording_id',
  );

  $$RecordedLapRowsTableProcessedTableManager get recordedLapRowsRefs {
    final manager = $$RecordedLapRowsTableTableManager(
      $_db,
      $_db.recordedLapRows,
    ).filter((f) => f.recordingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _recordedLapRowsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$RecordedSampleRowsTable, List<RecordedSampleRow>>
  _recordedSampleRowsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.recordedSampleRows,
        aliasName:
            'recorded_session_rows__id__recorded_sample_rows__recording_id',
      );

  $$RecordedSampleRowsTableProcessedTableManager get recordedSampleRowsRefs {
    final manager = $$RecordedSampleRowsTableTableManager(
      $_db,
      $_db.recordedSampleRows,
    ).filter((f) => f.recordingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _recordedSampleRowsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RecordedSessionRowsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordedSessionRowsTable> {
  $$RecordedSessionRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackConfigId => $composableBuilder(
    column: $table.trackConfigId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get startedAt =>
      $composableBuilder(
        column: $table.startedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get endedAt =>
      $composableBuilder(
        column: $table.endedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteSessionId => $composableBuilder(
    column: $table.remoteSessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get failureMessage => $composableBuilder(
    column: $table.failureMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
        column: $table.createdAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  Expression<bool> recordedLapRowsRefs(
    Expression<bool> Function($$RecordedLapRowsTableFilterComposer f) f,
  ) {
    final $$RecordedLapRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.recordedLapRows,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordedLapRowsTableFilterComposer(
            $db: $db,
            $table: $db.recordedLapRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> recordedSampleRowsRefs(
    Expression<bool> Function($$RecordedSampleRowsTableFilterComposer f) f,
  ) {
    final $$RecordedSampleRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.recordedSampleRows,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordedSampleRowsTableFilterComposer(
            $db: $db,
            $table: $db.recordedSampleRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordedSessionRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordedSessionRowsTable> {
  $$RecordedSessionRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackConfigId => $composableBuilder(
    column: $table.trackConfigId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteSessionId => $composableBuilder(
    column: $table.remoteSessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failureMessage => $composableBuilder(
    column: $table.failureMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordedSessionRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordedSessionRowsTable> {
  $$RecordedSessionRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackConfigId => $composableBuilder(
    column: $table.trackConfigId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteSessionId => $composableBuilder(
    column: $table.remoteSessionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get failureMessage => $composableBuilder(
    column: $table.failureMessage,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> recordedLapRowsRefs<T extends Object>(
    Expression<T> Function($$RecordedLapRowsTableAnnotationComposer a) f,
  ) {
    final $$RecordedLapRowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.recordedLapRows,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordedLapRowsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordedLapRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> recordedSampleRowsRefs<T extends Object>(
    Expression<T> Function($$RecordedSampleRowsTableAnnotationComposer a) f,
  ) {
    final $$RecordedSampleRowsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.recordedSampleRows,
          getReferencedColumn: (t) => t.recordingId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecordedSampleRowsTableAnnotationComposer(
                $db: $db,
                $table: $db.recordedSampleRows,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$RecordedSessionRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordedSessionRowsTable,
          RecordedSessionRow,
          $$RecordedSessionRowsTableFilterComposer,
          $$RecordedSessionRowsTableOrderingComposer,
          $$RecordedSessionRowsTableAnnotationComposer,
          $$RecordedSessionRowsTableCreateCompanionBuilder,
          $$RecordedSessionRowsTableUpdateCompanionBuilder,
          (RecordedSessionRow, $$RecordedSessionRowsTableReferences),
          RecordedSessionRow,
          PrefetchHooks Function({
            bool recordedLapRowsRefs,
            bool recordedSampleRowsRefs,
          })
        > {
  $$RecordedSessionRowsTableTableManager(
    _$AppDatabase db,
    $RecordedSessionRowsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordedSessionRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordedSessionRowsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$RecordedSessionRowsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> trackConfigId = const Value.absent(),
                Value<String> sessionType = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> uploadState = const Value.absent(),
                Value<String?> remoteSessionId = const Value.absent(),
                Value<String?> failureMessage = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordedSessionRowsCompanion(
                id: id,
                trackConfigId: trackConfigId,
                sessionType: sessionType,
                startedAt: startedAt,
                endedAt: endedAt,
                uploadState: uploadState,
                remoteSessionId: remoteSessionId,
                failureMessage: failureMessage,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> trackConfigId = const Value.absent(),
                Value<String> sessionType = const Value.absent(),
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                required String uploadState,
                Value<String?> remoteSessionId = const Value.absent(),
                Value<String?> failureMessage = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => RecordedSessionRowsCompanion.insert(
                id: id,
                trackConfigId: trackConfigId,
                sessionType: sessionType,
                startedAt: startedAt,
                endedAt: endedAt,
                uploadState: uploadState,
                remoteSessionId: remoteSessionId,
                failureMessage: failureMessage,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RecordedSessionRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({recordedLapRowsRefs = false, recordedSampleRowsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (recordedLapRowsRefs) db.recordedLapRows,
                    if (recordedSampleRowsRefs) db.recordedSampleRows,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (recordedLapRowsRefs)
                        await $_getPrefetchedData<
                          RecordedSessionRow,
                          $RecordedSessionRowsTable,
                          RecordedLapRow
                        >(
                          currentTable: table,
                          referencedTable: $$RecordedSessionRowsTableReferences
                              ._recordedLapRowsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecordedSessionRowsTableReferences(
                                db,
                                table,
                                p0,
                              ).recordedLapRowsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.recordingId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (recordedSampleRowsRefs)
                        await $_getPrefetchedData<
                          RecordedSessionRow,
                          $RecordedSessionRowsTable,
                          RecordedSampleRow
                        >(
                          currentTable: table,
                          referencedTable: $$RecordedSessionRowsTableReferences
                              ._recordedSampleRowsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecordedSessionRowsTableReferences(
                                db,
                                table,
                                p0,
                              ).recordedSampleRowsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.recordingId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RecordedSessionRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordedSessionRowsTable,
      RecordedSessionRow,
      $$RecordedSessionRowsTableFilterComposer,
      $$RecordedSessionRowsTableOrderingComposer,
      $$RecordedSessionRowsTableAnnotationComposer,
      $$RecordedSessionRowsTableCreateCompanionBuilder,
      $$RecordedSessionRowsTableUpdateCompanionBuilder,
      (RecordedSessionRow, $$RecordedSessionRowsTableReferences),
      RecordedSessionRow,
      PrefetchHooks Function({
        bool recordedLapRowsRefs,
        bool recordedSampleRowsRefs,
      })
    >;
typedef $$RecordedLapRowsTableCreateCompanionBuilder =
    RecordedLapRowsCompanion Function({
      required String recordingId,
      required int lapNumber,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      Value<int?> durationMs,
      Value<int> rowid,
    });
typedef $$RecordedLapRowsTableUpdateCompanionBuilder =
    RecordedLapRowsCompanion Function({
      Value<String> recordingId,
      Value<int> lapNumber,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<int?> durationMs,
      Value<int> rowid,
    });

final class $$RecordedLapRowsTableReferences
    extends
        BaseReferences<_$AppDatabase, $RecordedLapRowsTable, RecordedLapRow> {
  $$RecordedLapRowsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RecordedSessionRowsTable _recordingIdTable(_$AppDatabase db) =>
      db.recordedSessionRows.createAlias(
        'recorded_lap_rows__recording_id__recorded_session_rows__id',
      );

  $$RecordedSessionRowsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<String>('recording_id')!;

    final manager = $$RecordedSessionRowsTableTableManager(
      $_db,
      $_db.recordedSessionRows,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RecordedLapRowsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordedLapRowsTable> {
  $$RecordedLapRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get lapNumber => $composableBuilder(
    column: $table.lapNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get startedAt =>
      $composableBuilder(
        column: $table.startedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get endedAt =>
      $composableBuilder(
        column: $table.endedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordedSessionRowsTableFilterComposer get recordingId {
    final $$RecordedSessionRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordedSessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordedSessionRowsTableFilterComposer(
            $db: $db,
            $table: $db.recordedSessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RecordedLapRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordedLapRowsTable> {
  $$RecordedLapRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get lapNumber => $composableBuilder(
    column: $table.lapNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordedSessionRowsTableOrderingComposer get recordingId {
    final $$RecordedSessionRowsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.recordingId,
          referencedTable: $db.recordedSessionRows,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecordedSessionRowsTableOrderingComposer(
                $db: $db,
                $table: $db.recordedSessionRows,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$RecordedLapRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordedLapRowsTable> {
  $$RecordedLapRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get lapNumber =>
      $composableBuilder(column: $table.lapNumber, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  $$RecordedSessionRowsTableAnnotationComposer get recordingId {
    final $$RecordedSessionRowsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.recordingId,
          referencedTable: $db.recordedSessionRows,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecordedSessionRowsTableAnnotationComposer(
                $db: $db,
                $table: $db.recordedSessionRows,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$RecordedLapRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordedLapRowsTable,
          RecordedLapRow,
          $$RecordedLapRowsTableFilterComposer,
          $$RecordedLapRowsTableOrderingComposer,
          $$RecordedLapRowsTableAnnotationComposer,
          $$RecordedLapRowsTableCreateCompanionBuilder,
          $$RecordedLapRowsTableUpdateCompanionBuilder,
          (RecordedLapRow, $$RecordedLapRowsTableReferences),
          RecordedLapRow,
          PrefetchHooks Function({bool recordingId})
        > {
  $$RecordedLapRowsTableTableManager(
    _$AppDatabase db,
    $RecordedLapRowsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordedLapRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordedLapRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordedLapRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> recordingId = const Value.absent(),
                Value<int> lapNumber = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordedLapRowsCompanion(
                recordingId: recordingId,
                lapNumber: lapNumber,
                startedAt: startedAt,
                endedAt: endedAt,
                durationMs: durationMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String recordingId,
                required int lapNumber,
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordedLapRowsCompanion.insert(
                recordingId: recordingId,
                lapNumber: lapNumber,
                startedAt: startedAt,
                endedAt: endedAt,
                durationMs: durationMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RecordedLapRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (recordingId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.recordingId,
                                referencedTable:
                                    $$RecordedLapRowsTableReferences
                                        ._recordingIdTable(db),
                                referencedColumn:
                                    $$RecordedLapRowsTableReferences
                                        ._recordingIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RecordedLapRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordedLapRowsTable,
      RecordedLapRow,
      $$RecordedLapRowsTableFilterComposer,
      $$RecordedLapRowsTableOrderingComposer,
      $$RecordedLapRowsTableAnnotationComposer,
      $$RecordedLapRowsTableCreateCompanionBuilder,
      $$RecordedLapRowsTableUpdateCompanionBuilder,
      (RecordedLapRow, $$RecordedLapRowsTableReferences),
      RecordedLapRow,
      PrefetchHooks Function({bool recordingId})
    >;
typedef $$RecordedSampleRowsTableCreateCompanionBuilder =
    RecordedSampleRowsCompanion Function({
      Value<int> id,
      required String recordingId,
      required int lapNumber,
      required double elapsedS,
      required double lat,
      required double lng,
      Value<double> accuracyM,
      Value<double> altitudeM,
      Value<double> speedMph,
      Value<double> heading,
      Value<double> accelX,
      Value<double> accelY,
      Value<double> accelZ,
      Value<String?> obd,
      Value<bool> obdUpdate,
      required DateTime recordedAt,
    });
typedef $$RecordedSampleRowsTableUpdateCompanionBuilder =
    RecordedSampleRowsCompanion Function({
      Value<int> id,
      Value<String> recordingId,
      Value<int> lapNumber,
      Value<double> elapsedS,
      Value<double> lat,
      Value<double> lng,
      Value<double> accuracyM,
      Value<double> altitudeM,
      Value<double> speedMph,
      Value<double> heading,
      Value<double> accelX,
      Value<double> accelY,
      Value<double> accelZ,
      Value<String?> obd,
      Value<bool> obdUpdate,
      Value<DateTime> recordedAt,
    });

final class $$RecordedSampleRowsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $RecordedSampleRowsTable,
          RecordedSampleRow
        > {
  $$RecordedSampleRowsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RecordedSessionRowsTable _recordingIdTable(_$AppDatabase db) =>
      db.recordedSessionRows.createAlias(
        'recorded_sample_rows__recording_id__recorded_session_rows__id',
      );

  $$RecordedSessionRowsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<String>('recording_id')!;

    final manager = $$RecordedSessionRowsTableTableManager(
      $_db,
      $_db.recordedSessionRows,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RecordedSampleRowsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordedSampleRowsTable> {
  $$RecordedSampleRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lapNumber => $composableBuilder(
    column: $table.lapNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get elapsedS => $composableBuilder(
    column: $table.elapsedS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speedMph => $composableBuilder(
    column: $table.speedMph,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get heading => $composableBuilder(
    column: $table.heading,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accelX => $composableBuilder(
    column: $table.accelX,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accelY => $composableBuilder(
    column: $table.accelY,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accelZ => $composableBuilder(
    column: $table.accelZ,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get obd => $composableBuilder(
    column: $table.obd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get obdUpdate => $composableBuilder(
    column: $table.obdUpdate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get recordedAt =>
      $composableBuilder(
        column: $table.recordedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$RecordedSessionRowsTableFilterComposer get recordingId {
    final $$RecordedSessionRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordedSessionRows,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordedSessionRowsTableFilterComposer(
            $db: $db,
            $table: $db.recordedSessionRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RecordedSampleRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordedSampleRowsTable> {
  $$RecordedSampleRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lapNumber => $composableBuilder(
    column: $table.lapNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get elapsedS => $composableBuilder(
    column: $table.elapsedS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speedMph => $composableBuilder(
    column: $table.speedMph,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get heading => $composableBuilder(
    column: $table.heading,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accelX => $composableBuilder(
    column: $table.accelX,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accelY => $composableBuilder(
    column: $table.accelY,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accelZ => $composableBuilder(
    column: $table.accelZ,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get obd => $composableBuilder(
    column: $table.obd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get obdUpdate => $composableBuilder(
    column: $table.obdUpdate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordedSessionRowsTableOrderingComposer get recordingId {
    final $$RecordedSessionRowsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.recordingId,
          referencedTable: $db.recordedSessionRows,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecordedSessionRowsTableOrderingComposer(
                $db: $db,
                $table: $db.recordedSessionRows,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$RecordedSampleRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordedSampleRowsTable> {
  $$RecordedSampleRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get lapNumber =>
      $composableBuilder(column: $table.lapNumber, builder: (column) => column);

  GeneratedColumn<double> get elapsedS =>
      $composableBuilder(column: $table.elapsedS, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lng =>
      $composableBuilder(column: $table.lng, builder: (column) => column);

  GeneratedColumn<double> get accuracyM =>
      $composableBuilder(column: $table.accuracyM, builder: (column) => column);

  GeneratedColumn<double> get altitudeM =>
      $composableBuilder(column: $table.altitudeM, builder: (column) => column);

  GeneratedColumn<double> get speedMph =>
      $composableBuilder(column: $table.speedMph, builder: (column) => column);

  GeneratedColumn<double> get heading =>
      $composableBuilder(column: $table.heading, builder: (column) => column);

  GeneratedColumn<double> get accelX =>
      $composableBuilder(column: $table.accelX, builder: (column) => column);

  GeneratedColumn<double> get accelY =>
      $composableBuilder(column: $table.accelY, builder: (column) => column);

  GeneratedColumn<double> get accelZ =>
      $composableBuilder(column: $table.accelZ, builder: (column) => column);

  GeneratedColumn<String> get obd =>
      $composableBuilder(column: $table.obd, builder: (column) => column);

  GeneratedColumn<bool> get obdUpdate =>
      $composableBuilder(column: $table.obdUpdate, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get recordedAt =>
      $composableBuilder(
        column: $table.recordedAt,
        builder: (column) => column,
      );

  $$RecordedSessionRowsTableAnnotationComposer get recordingId {
    final $$RecordedSessionRowsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.recordingId,
          referencedTable: $db.recordedSessionRows,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecordedSessionRowsTableAnnotationComposer(
                $db: $db,
                $table: $db.recordedSessionRows,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$RecordedSampleRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordedSampleRowsTable,
          RecordedSampleRow,
          $$RecordedSampleRowsTableFilterComposer,
          $$RecordedSampleRowsTableOrderingComposer,
          $$RecordedSampleRowsTableAnnotationComposer,
          $$RecordedSampleRowsTableCreateCompanionBuilder,
          $$RecordedSampleRowsTableUpdateCompanionBuilder,
          (RecordedSampleRow, $$RecordedSampleRowsTableReferences),
          RecordedSampleRow,
          PrefetchHooks Function({bool recordingId})
        > {
  $$RecordedSampleRowsTableTableManager(
    _$AppDatabase db,
    $RecordedSampleRowsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordedSampleRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordedSampleRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordedSampleRowsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> recordingId = const Value.absent(),
                Value<int> lapNumber = const Value.absent(),
                Value<double> elapsedS = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> lng = const Value.absent(),
                Value<double> accuracyM = const Value.absent(),
                Value<double> altitudeM = const Value.absent(),
                Value<double> speedMph = const Value.absent(),
                Value<double> heading = const Value.absent(),
                Value<double> accelX = const Value.absent(),
                Value<double> accelY = const Value.absent(),
                Value<double> accelZ = const Value.absent(),
                Value<String?> obd = const Value.absent(),
                Value<bool> obdUpdate = const Value.absent(),
                Value<DateTime> recordedAt = const Value.absent(),
              }) => RecordedSampleRowsCompanion(
                id: id,
                recordingId: recordingId,
                lapNumber: lapNumber,
                elapsedS: elapsedS,
                lat: lat,
                lng: lng,
                accuracyM: accuracyM,
                altitudeM: altitudeM,
                speedMph: speedMph,
                heading: heading,
                accelX: accelX,
                accelY: accelY,
                accelZ: accelZ,
                obd: obd,
                obdUpdate: obdUpdate,
                recordedAt: recordedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String recordingId,
                required int lapNumber,
                required double elapsedS,
                required double lat,
                required double lng,
                Value<double> accuracyM = const Value.absent(),
                Value<double> altitudeM = const Value.absent(),
                Value<double> speedMph = const Value.absent(),
                Value<double> heading = const Value.absent(),
                Value<double> accelX = const Value.absent(),
                Value<double> accelY = const Value.absent(),
                Value<double> accelZ = const Value.absent(),
                Value<String?> obd = const Value.absent(),
                Value<bool> obdUpdate = const Value.absent(),
                required DateTime recordedAt,
              }) => RecordedSampleRowsCompanion.insert(
                id: id,
                recordingId: recordingId,
                lapNumber: lapNumber,
                elapsedS: elapsedS,
                lat: lat,
                lng: lng,
                accuracyM: accuracyM,
                altitudeM: altitudeM,
                speedMph: speedMph,
                heading: heading,
                accelX: accelX,
                accelY: accelY,
                accelZ: accelZ,
                obd: obd,
                obdUpdate: obdUpdate,
                recordedAt: recordedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RecordedSampleRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (recordingId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.recordingId,
                                referencedTable:
                                    $$RecordedSampleRowsTableReferences
                                        ._recordingIdTable(db),
                                referencedColumn:
                                    $$RecordedSampleRowsTableReferences
                                        ._recordingIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RecordedSampleRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordedSampleRowsTable,
      RecordedSampleRow,
      $$RecordedSampleRowsTableFilterComposer,
      $$RecordedSampleRowsTableOrderingComposer,
      $$RecordedSampleRowsTableAnnotationComposer,
      $$RecordedSampleRowsTableCreateCompanionBuilder,
      $$RecordedSampleRowsTableUpdateCompanionBuilder,
      (RecordedSampleRow, $$RecordedSampleRowsTableReferences),
      RecordedSampleRow,
      PrefetchHooks Function({bool recordingId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$TrackRowsTableTableManager get trackRows =>
      $$TrackRowsTableTableManager(_db, _db.trackRows);
  $$TrackConfigRowsTableTableManager get trackConfigRows =>
      $$TrackConfigRowsTableTableManager(_db, _db.trackConfigRows);
  $$SessionRowsTableTableManager get sessionRows =>
      $$SessionRowsTableTableManager(_db, _db.sessionRows);
  $$SessionSummaryRowsTableTableManager get sessionSummaryRows =>
      $$SessionSummaryRowsTableTableManager(_db, _db.sessionSummaryRows);
  $$LapRowsTableTableManager get lapRows =>
      $$LapRowsTableTableManager(_db, _db.lapRows);
  $$SampleRowsTableTableManager get sampleRows =>
      $$SampleRowsTableTableManager(_db, _db.sampleRows);
  $$RecordedSessionRowsTableTableManager get recordedSessionRows =>
      $$RecordedSessionRowsTableTableManager(_db, _db.recordedSessionRows);
  $$RecordedLapRowsTableTableManager get recordedLapRows =>
      $$RecordedLapRowsTableTableManager(_db, _db.recordedLapRows);
  $$RecordedSampleRowsTableTableManager get recordedSampleRows =>
      $$RecordedSampleRowsTableTableManager(_db, _db.recordedSampleRows);
}
