import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/export/export_providers.dart';
import '../../../services/export/file_exporter.dart';
import 'racerender_csv.dart';

@immutable
class SessionExportState {
  const SessionExportState({
    this.isExporting = false,
    this.samplesFetched = 0,
    this.failure,
  });

  final bool isExporting;

  /// Samples pulled so far, for a progress line. A long session is tens of
  /// thousands of rows over a paddock connection, and a button that does
  /// nothing visible for thirty seconds reads as broken.
  final int samplesFetched;

  final AppFailure? failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionExportState &&
          other.isExporting == isExporting &&
          other.samplesFetched == samplesFetched &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(isExporting, samplesFetched, failure);
}

/// Exports one session as a RaceRender data file.
///
/// Server-sourced rather than reading the local database: a session recorded
/// on another phone, or one whose local copy has been reaped after upload,
/// must still be exportable. Perseus is the only place that always has the
/// whole thing.
class SessionExportController
    extends AutoDisposeFamilyNotifier<SessionExportState, String> {
  SessionsApi get _api => ref.read(sessionsApiProvider);

  FileExporter get _exporter => ref.read(fileExporterProvider);

  @override
  SessionExportState build(String arg) => const SessionExportState();

  /// Fetches, formats and hands off. Overlapping calls are ignored.
  ///
  /// [trackName] and [startedAt] only name the file; a session missing either
  /// still exports.
  Future<void> export({
    String? trackName,
    DateTime? startedAt,
    Rect? originRect,
  }) async {
    if (state.isExporting) return;
    state = const SessionExportState(isExporting: true);

    final Result<List<ApiTelemetrySample>> samples = await _api.allSamples(
      arg,
      onProgress: (int fetched) {
        // The controller can outlive the screen that started the export.
        if (!state.isExporting) return;
        state = SessionExportState(isExporting: true, samplesFetched: fetched);
      },
    );

    switch (samples) {
      case Err<List<ApiTelemetrySample>>(:final AppFailure failure):
        state = SessionExportState(failure: failure);
        return;

      case Ok<List<ApiTelemetrySample>>(:final List<ApiTelemetrySample> value):
        // Laps are best-effort: they only add `# Lap` tags, and a file with a
        // Lap column but no tags is still a valid, useful export. Failing the
        // whole thing over them would trade a complete artifact for none.
        final List<ApiLap> laps =
            (await _api.laps(arg)).valueOrNull ?? const <ApiLap>[];

        final String csv = RaceRenderCsv.build(samples: value, laps: laps);
        final String fileName = RaceRenderCsv.fileName(
          trackName: trackName,
          startedAt: startedAt,
        );

        switch (await _exporter.shareTextFile(
          fileName: fileName,
          contents: csv,
          subject: fileName,
          originRect: originRect,
        )) {
          case Err<void>(:final AppFailure failure):
            state = SessionExportState(failure: failure);
          case Ok<void>():
            state = const SessionExportState();
        }
    }
  }

  void clearFailure() {
    if (state.failure == null) return;
    state = const SessionExportState();
  }
}

final AutoDisposeNotifierProviderFamily<
  SessionExportController,
  SessionExportState,
  String
>
sessionExportControllerProvider =
    AutoDisposeNotifierProviderFamily<
      SessionExportController,
      SessionExportState,
      String
    >(SessionExportController.new, name: 'sessionExportController');
