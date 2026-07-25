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
          ..write('updatedAt: $updatedAt')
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
          other.updatedAt == this.updatedAt);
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
    lengthM,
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
    if (data.containsKey('length_m')) {
      context.handle(
        _lengthMMeta,
        lengthM.isAcceptableOrUnknown(data['length_m']!, _lengthMMeta),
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
      lengthM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}length_m'],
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
  final double? lengthM;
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
    this.lengthM,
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
    if (!nullToAbsent || lengthM != null) {
      map['length_m'] = Variable<double>(lengthM);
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
      lengthM: lengthM == null && nullToAbsent
          ? const Value.absent()
          : Value(lengthM),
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
      lengthM: serializer.fromJson<double?>(json['lengthM']),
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
      'lengthM': serializer.toJson<double?>(lengthM),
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
    Value<double?> lengthM = const Value.absent(),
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
    lengthM: lengthM.present ? lengthM.value : this.lengthM,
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
      lengthM: data.lengthM.present ? data.lengthM.value : this.lengthM,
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
          ..write('lengthM: $lengthM, ')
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
    lengthM,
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
          other.lengthM == this.lengthM &&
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
  final Value<double?> lengthM;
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
    this.lengthM = const Value.absent(),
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
    this.lengthM = const Value.absent(),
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
    Expression<double>? lengthM,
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
      if (lengthM != null) 'length_m': lengthM,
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
    Value<double?>? lengthM,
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
      lengthM: lengthM ?? this.lengthM,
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
    if (lengthM.present) {
      map['length_m'] = Variable<double>(lengthM.value);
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
          ..write('lengthM: $lengthM, ')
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

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $TrackRowsTable trackRows = $TrackRowsTable(this);
  late final $TrackConfigRowsTable trackConfigRows = $TrackConfigRowsTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    trackRows,
    trackConfigRows,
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
      Value<int> rowid,
    });

final class $$TrackRowsTableReferences
    extends BaseReferences<_$AppDatabase, $TrackRowsTable, TrackRow> {
  $$TrackRowsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TrackConfigRowsTable, List<TrackConfigRow>>
  _trackConfigRowsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.trackConfigRows,
    aliasName: $_aliasNameGenerator(
      db.trackRows.id,
      db.trackConfigRows.trackId,
    ),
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
      Value<double?> lengthM,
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
      Value<double?> lengthM,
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
      db.trackRows.createAlias(
        $_aliasNameGenerator(db.trackConfigRows.trackId, db.trackRows.id),
      );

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

  ColumnFilters<double> get lengthM => $composableBuilder(
    column: $table.lengthM,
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

  ColumnOrderings<double> get lengthM => $composableBuilder(
    column: $table.lengthM,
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

  GeneratedColumn<double> get lengthM =>
      $composableBuilder(column: $table.lengthM, builder: (column) => column);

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
                Value<double?> lengthM = const Value.absent(),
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
                lengthM: lengthM,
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
                Value<double?> lengthM = const Value.absent(),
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
                lengthM: lengthM,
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

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$TrackRowsTableTableManager get trackRows =>
      $$TrackRowsTableTableManager(_db, _db.trackRows);
  $$TrackConfigRowsTableTableManager get trackConfigRows =>
      $$TrackConfigRowsTableTableManager(_db, _db.trackConfigRows);
}
