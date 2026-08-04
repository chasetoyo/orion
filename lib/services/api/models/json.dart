/// Null-tolerant JSON readers.
///
/// Go's `encoding/json` omits zero values, so almost every field can be absent.
/// These accessors keep `fromJson` bodies flat and free of casts.
extension JsonReader on Map<String, Object?> {
  String string(String key, {String fallback = ''}) {
    final Object? value = this[key];
    return value is String ? value : fallback;
  }

  String? stringOrNull(String key) {
    final Object? value = this[key];
    return value is String && value.isNotEmpty ? value : null;
  }

  bool boolean(String key, {bool fallback = false}) {
    final Object? value = this[key];
    return value is bool ? value : fallback;
  }

  int integer(String key, {int fallback = 0}) {
    final Object? value = this[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  int? integerOrNull(String key) {
    final Object? value = this[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  /// For fields Go always emits (no `omitempty`) but that are still worth
  /// reading defensively — a telemetry sample's `lat`/`accel_x` and friends.
  double doubleValue(String key, {double fallback = 0.0}) {
    return doubleOrNull(key) ?? fallback;
  }

  double? doubleOrNull(String key) {
    final Object? value = this[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// RFC3339 timestamps, as emitted by Go's `time.Time`.
  DateTime? dateTimeOrNull(String key) {
    final Object? value = this[key];
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  /// A calendar date — a birthday, not a moment.
  ///
  /// Go still sends these as a full RFC3339 timestamp at midnight UTC, so
  /// [dateTimeOrNull] would drag them into the local zone and land a birthday
  /// on the day before anywhere west of Greenwich. Only the date part is read,
  /// and it is kept as local midnight so display and re-submission agree.
  DateTime? dateOrNull(String key) {
    final Object? value = this[key];
    if (value is! String || value.isEmpty) return null;
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed == null) return null;
    final DateTime utc = parsed.isUtc ? parsed : parsed.toUtc();
    return DateTime(utc.year, utc.month, utc.day);
  }

  Map<String, Object?>? objectOrNull(String key) {
    final Object? value = this[key];
    if (value is Map<String, Object?>) return value;
    if (value is Map<Object?, Object?>) {
      return value.map(
        (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
      );
    }
    return null;
  }
}

/// Formats a calendar date the way the backend parses one.
///
/// Perseus reads `birthday` with `time.Parse("2006-01-02", …)` and silently
/// stores NULL when that fails, so a full RFC3339 timestamp is not a stricter
/// version of this — it is a value that never arrives. The local date is used
/// as written; converting to UTC first would move a birthday a day.
String formatApiDate(DateTime date) {
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}-$month-$day';
}

/// Drops null-valued entries so PATCH-style payloads only carry what changed.
Map<String, Object?> pruneNulls(Map<String, Object?> json) {
  return <String, Object?>{
    for (final MapEntry<String, Object?> entry in json.entries)
      if (entry.value != null) entry.key: entry.value,
  };
}
