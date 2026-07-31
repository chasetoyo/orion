import '../../../services/api/models/api_session.dart';

/// Writes a session out as a RaceRender data file.
///
/// The column set is not a translation so much as a rename: Perseus'
/// `telemetry_samples` was designed against this format, and its columns line
/// up one-for-one and in order with RaceRender's own sample file —
/// `elapsed_s` → `Time`, `gps_delay_s` → `GPS_Delay`, `accel_x/y/z` → `X/Y/Z`,
/// and so on. Nothing here resamples, interpolates or derives; that is
/// RaceRender's job and it does it better with the raw rows.
///
/// Pure by design: no IO, no providers, no `BuildContext`. The whole format is
/// then testable against the spec without a file system.
abstract final class RaceRenderCsv {
  /// The first line, and not optional.
  ///
  /// RaceRender reads a file without it as a plain datalogger dump, which
  /// silently disables the three features this exporter depends on: `# Lap`
  /// tags, `GPS_Delay`, and separate OBD interpolation.
  static const String magicLine = '# RaceRender Data';

  /// Columns that are always written, in the order RaceRender's own sample
  /// file uses. `Time` is first because the spec notes it "may also need to
  /// be the first column in the file".
  static const List<String> fixedColumns = <String>[
    'Time',
    'Lap',
    'GPS_Update',
    'GPS_Delay',
    'Accuracy (m)',
    'Latitude',
    'Longitude',
    'Altitude (m)',
    'Speed (MPH)',
    'Heading',
    'X',
    'Y',
    'Z',
  ];

  /// Suffix that marks a column as OBD-sourced.
  ///
  /// Tells RaceRender to interpolate those channels separately, because OBD
  /// is logged at a different rate from GPS — without it, engine values step
  /// in blocks against a smoothly moving map.
  static const String obdSuffix = ' *OBD';

  /// Builds the file.
  ///
  /// [laps] supplies the `# Lap` tags; pass an empty list to omit them, and
  /// RaceRender falls back to the `Lap` column. Only closed laps produce a
  /// tag — an in-progress lap has no completed time to report.
  static String build({
    required List<ApiTelemetrySample> samples,
    List<ApiLap> laps = const <ApiLap>[],
  }) {
    // The spec requires chronological rows, and sorting here means the
    // exporter does not have to trust the order the endpoint happened to
    // return. Stable, so equal timestamps keep their relative order.
    final List<ApiTelemetrySample> ordered = <ApiTelemetrySample>[...samples]
      ..sort(
        (ApiTelemetrySample a, ApiTelemetrySample b) =>
            a.elapsedS.compareTo(b.elapsedS),
      );

    final List<String> obdColumns = _obdColumns(ordered);
    final Map<int, int> lapDurations = <int, int>{
      for (final ApiLap lap in laps)
        if (lap.durationMs case final int duration) lap.lapNumber: duration,
    };

    final StringBuffer out = StringBuffer()
      ..writeln(magicLine)
      ..writeln(_headerRow(obdColumns));

    int? previousLap;
    for (final ApiTelemetrySample sample in ordered) {
      final int? lap = sample.lapNumber;
      if (lap != null && lap != previousLap) {
        // A lap's tag belongs immediately before the first row of the *next*
        // lap: that is where it is chronologically correct, and the spec
        // requires the tags themselves to be in order.
        _writeLapTags(out, lapDurations, from: previousLap, to: lap);
        previousLap = lap;
      }
      out.writeln(_dataRow(sample, obdColumns));
    }

    return out.toString();
  }

  /// A suggested file name, safe on both platforms.
  static String fileName({String? trackName, DateTime? startedAt}) {
    final String track = _slug(trackName ?? 'session');
    final DateTime when = (startedAt ?? DateTime.now()).toLocal();
    final String stamp =
        '${when.year.toString().padLeft(4, '0')}'
        '${when.month.toString().padLeft(2, '0')}'
        '${when.day.toString().padLeft(2, '0')}'
        '-'
        '${when.hour.toString().padLeft(2, '0')}'
        '${when.minute.toString().padLeft(2, '0')}';
    return 'orion-$track-$stamp.csv';
  }

  static String _headerRow(List<String> obdColumns) {
    return <String>[
      ...fixedColumns,
      // OBD_Update only earns its place when there is OBD data to interpolate.
      if (obdColumns.isNotEmpty) ...<String>[
        'OBD_Update',
        for (final String column in obdColumns) '$column$obdSuffix',
      ],
    ].map(_escape).join(',');
  }

  static String _dataRow(ApiTelemetrySample sample, List<String> obdColumns) {
    return <String>[
      _fixed(sample.elapsedS, 3),
      // Omitted rather than defaulted to 0: lap 0 is the out-lap, a real value
      // that would be indistinguishable from "unknown" if it were the filler.
      sample.lapNumber?.toString() ?? '',
      _flag(sample.gpsUpdate),
      _fixed(sample.gpsDelaySeconds, 2),
      _fixed(sample.accuracyM, 2),
      _fixed(sample.lat, 7),
      _fixed(sample.lng, 7),
      _fixed(sample.altitudeM, 2),
      _fixed(sample.speedMph, 2),
      _fixed(sample.heading, 1),
      _fixed(sample.accelX, 3),
      _fixed(sample.accelY, 3),
      _fixed(sample.accelZ, 3),
      if (obdColumns.isNotEmpty) ...<String>[
        _flag(sample.obdUpdate),
        for (final String column in obdColumns) _obdValue(sample.obd[column]),
      ],
    ].map(_escape).join(',');
  }

  /// Every OBD channel appearing anywhere in the session, sorted so the same
  /// data always produces the same header.
  static List<String> _obdColumns(List<ApiTelemetrySample> samples) {
    final Set<String> keys = <String>{};
    for (final ApiTelemetrySample sample in samples) {
      keys.addAll(sample.obd.keys);
    }
    return keys.toList()..sort();
  }

  static void _writeLapTags(
    StringBuffer out,
    Map<int, int> lapDurations, {
    required int? from,
    required int to,
  }) {
    // Every lap between the previous row's lap and this one, so a lap with no
    // samples of its own still gets its tag rather than being skipped.
    for (int lap = from ?? 0; lap < to; lap++) {
      final int? duration = lapDurations[lap];
      if (duration == null) continue;
      out.writeln('# Lap $lap: ${formatLapTime(duration)}');
    }
  }

  /// `hh:mm:ss.nn`, the only format the spec accepts for a `# Lap` tag.
  ///
  /// Hundredths, not milliseconds — a third decimal place is silently
  /// mis-parsed rather than rejected.
  static String formatLapTime(int milliseconds) {
    final int clamped = milliseconds < 0 ? 0 : milliseconds;
    final int hours = clamped ~/ 3600000;
    final int minutes = (clamped % 3600000) ~/ 60000;
    final int seconds = (clamped % 60000) ~/ 1000;
    final int hundredths = (clamped % 1000) ~/ 10;
    return '${_pad(hours)}:${_pad(minutes)}:${_pad(seconds)}'
        '.${_pad(hundredths)}';
  }

  static String _obdValue(Object? value) {
    return switch (value) {
      null => '',
      final num n => _fixed(n.toDouble(), 2),
      _ => value.toString(),
    };
  }

  static String _flag(bool value) => value ? '1' : '0';

  static String _fixed(double value, int decimals) {
    // NaN and infinity reach here only from a corrupt row, and writing either
    // literally produces a file RaceRender rejects outright.
    if (value.isNaN || value.isInfinite) return '0';
    return value.toStringAsFixed(decimals);
  }

  static String _pad(int value) => value.toString().padLeft(2, '0');

  /// Quotes a field only when it would otherwise break the row.
  static String _escape(String value) {
    if (!value.contains(',') && !value.contains('"') && !value.contains('\n')) {
      return value;
    }
    return '"${value.replaceAll('"', '""')}"';
  }

  static String _slug(String raw) {
    final String cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return cleaned.isEmpty ? 'session' : cleaned;
  }
}
