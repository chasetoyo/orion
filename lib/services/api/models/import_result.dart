import 'api_session.dart';
import 'json.dart';

/// `ImportTrackResolution.outcome`: where the server filed, or would file, an
/// imported session.
enum ImportOutcome {
  provided('provided'),
  matched('matched'),

  /// A private layout on a track the catalog has.
  newLayout('new_layout'),

  /// A private track, drawn from the recording.
  newTrack('new_track'),

  /// No layout: the recording has no complete lap.
  none('none'),

  /// A value this app does not know, which must not fail an import that
  /// already succeeded.
  unknown('');

  const ImportOutcome(this.apiValue);

  final String apiValue;

  bool get createsTrack => this == newTrack || this == newLayout;

  static ImportOutcome parse(String? value) => values.firstWhere(
    (ImportOutcome outcome) => outcome.apiValue == value,
    orElse: () => unknown,
  );
}

/// `model.ImportResult` — what `POST /sessions/import` did, or on a dry run
/// would do.
class ImportResult {
  const ImportResult({
    required this.alreadyImported,
    required this.dryRun,
    required this.track,
    this.session,
    this.recording,
    this.warnings = const <String>[],
  });

  factory ImportResult.fromJson(Map<String, Object?> json) {
    final Object? session = json['session'];
    final Object? recording = json['recording'];
    final Object? track = json['track'];
    final Object? warnings = json['warnings'];
    return ImportResult(
      alreadyImported: json.boolean('already_imported'),
      dryRun: json.boolean('dry_run'),
      session: session is Map<String, Object?>
          ? ApiSession.fromJson(session)
          : null,
      recording: recording is Map<String, Object?>
          ? ImportRecordingSummary.fromJson(recording)
          : null,
      track: ImportTrackResolution.fromJson(
        track is Map<String, Object?> ? track : const <String, Object?>{},
      ),
      warnings: warnings is List<Object?>
          ? <String>[
              for (final Object? w in warnings)
                if (w is String) w,
            ]
          : const <String>[],
    );
  }

  /// The file was uploaded before; [session] is the first import, except on a
  /// dry run.
  final bool alreadyImported;
  final bool dryRun;

  /// Null on a dry run.
  final ApiSession? session;
  final ImportRecordingSummary? recording;
  final ImportTrackResolution track;
  final List<String> warnings;
}

/// `model.ImportRecordingSummary`.
class ImportRecordingSummary {
  const ImportRecordingSummary({
    this.source,
    this.vehicle,
    this.sha256,
    this.speedUnit,
    this.timeSource,
    this.startedAt,
    this.endedAt,
    this.durationS,
    this.laps = 0,
    this.samples = 0,
    this.skippedRows = 0,
    this.obdChannels = const <String>[],
  });

  factory ImportRecordingSummary.fromJson(Map<String, Object?> json) {
    final Object? channels = json['obd_channels'];
    return ImportRecordingSummary(
      source: json.stringOrNull('source'),
      vehicle: json.stringOrNull('vehicle'),
      sha256: json.stringOrNull('sha256'),
      speedUnit: json.stringOrNull('speed_unit'),
      timeSource: json.stringOrNull('time_source'),
      startedAt: json.dateTimeOrNull('started_at'),
      endedAt: json.dateTimeOrNull('ended_at'),
      durationS: json.doubleOrNull('duration_s'),
      laps: json.integer('laps'),
      samples: json.integer('samples'),
      skippedRows: json.integer('skipped_rows'),
      obdChannels: channels is List<Object?>
          ? <String>[
              for (final Object? c in channels)
                if (c is String) c,
            ]
          : const <String>[],
    );
  }

  final String? source;
  final String? vehicle;
  final String? sha256;
  final String? speedUnit;
  final String? timeSource;

  /// Whether the file said when it was recorded. Without that the server dates
  /// the session at the upload.
  bool get hasDate => timeSource != 'upload';
  final DateTime? startedAt;
  final DateTime? endedAt;
  final double? durationS;
  final int laps;
  final int samples;

  /// Rows without a valid position, counted rather than failing the import.
  final int skippedRows;
  final List<String> obdChannels;
}

/// `model.ImportTrackResolution` — which track the file was filed under.
class ImportTrackResolution {
  const ImportTrackResolution({
    this.outcome = ImportOutcome.unknown,
    this.trackId,
    this.trackName,
    this.trackConfigId,
    this.trackConfigName,
    this.candidates = 0,
    this.lengthErrorPct,
    this.startLineDistanceM,
  });

  factory ImportTrackResolution.fromJson(Map<String, Object?> json) {
    return ImportTrackResolution(
      outcome: ImportOutcome.parse(json.stringOrNull('outcome')),
      trackId: json.stringOrNull('track_id'),
      trackName: json.stringOrNull('track_name'),
      trackConfigId: json.stringOrNull('track_config_id'),
      trackConfigName: json.stringOrNull('track_config_name'),
      candidates: json.integer('candidates'),
      lengthErrorPct: json.doubleOrNull('length_error_pct'),
      startLineDistanceM: json.doubleOrNull('start_line_distance_m'),
    );
  }

  final ImportOutcome outcome;
  final String? trackId;
  final String? trackName;
  final String? trackConfigId;
  final String? trackConfigName;

  /// Catalog layouts considered. Zero with a new track means nothing is known
  /// near the recording.
  final int candidates;
  final double? lengthErrorPct;
  final double? startLineDistanceM;
}
