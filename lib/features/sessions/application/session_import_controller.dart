import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../services/analytics/analytics.dart';
import '../../../services/analytics/analytics_event.dart';
import '../../../services/analytics/analytics_providers.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/models/import_result.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/session_store.dart';
import '../../../services/files/document_picker.dart';
import '../../../services/files/file_providers.dart';
import '../../tracks/application/track_sync_controller.dart';
import 'session_sync_controller.dart';

enum SessionImportStep {
  /// Nothing chosen yet.
  choosing,

  /// The server is reading the file to say what an import would do.
  checking,

  /// [SessionImportState.preview] is there to look over.
  ready,
  importing,
}

@immutable
class SessionImportState {
  const SessionImportState({
    this.step = SessionImportStep.choosing,
    this.fileName,
    this.preview,
    this.failure,
  });

  final SessionImportStep step;
  final String? fileName;
  final ImportResult? preview;

  /// Why the last step didn't work. The step is the one to try again from.
  final AppFailure? failure;

  bool get isBusy =>
      step == SessionImportStep.checking || step == SessionImportStep.importing;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionImportState &&
          other.step == step &&
          other.fileName == fileName &&
          other.preview == preview &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(step, fileName, preview, failure);
}

/// Turns a file from another lap timer into a session.
///
/// The file goes up twice: once as a dry run, which writes nothing and says
/// which track it matched, and again to import it. An import can create a
/// track, so the driver sees that coming and gets to name it.
class SessionImportController extends AutoDisposeNotifier<SessionImportState> {
  PickedDocument? _document;

  /// The sheet can be dismissed while an upload runs. The import still
  /// finishes; only its state has nowhere to go.
  bool _disposed = false;

  @override
  SessionImportState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return const SessionImportState();
  }

  /// Opens the file browser, then checks what was picked. Backing out of the
  /// browser changes nothing.
  Future<void> choose() async {
    if (state.isBusy) return;
    final Result<PickedDocument?> picked = await ref
        .read(documentPickerProvider)
        .pick(maxBytes: SessionsApi.maxImportBytes);
    if (_disposed) return;
    await open(picked);
  }

  /// Checks a file, in place of whichever one was there. Null changes nothing.
  Future<void> open(Result<PickedDocument?> picked) async {
    switch (picked) {
      case Err<PickedDocument?>(:final AppFailure failure):
        _document = null;
        state = SessionImportState(failure: failure);
      case Ok<PickedDocument?>(value: final PickedDocument? document):
        if (document == null) return;
        _document = document;
        state = const SessionImportState();
        await check();
    }
  }

  /// Asks the server what importing the chosen file would do.
  Future<void> check() async {
    final PickedDocument? document = _document;
    if (document == null || state.isBusy) return;
    state = SessionImportState(
      step: SessionImportStep.checking,
      fileName: document.name,
    );
    final Result<ImportResult> result = await ref
        .read(sessionsApiProvider)
        .importFile(document.bytes, fileName: document.name, dryRun: true);
    // A shared file can replace this one while the server is reading it.
    if (_disposed || !identical(document, _document)) return;
    state = switch (result) {
      Err<ImportResult>(:final AppFailure failure) => SessionImportState(
        fileName: document.name,
        failure: failure,
      ),
      Ok<ImportResult>(:final ImportResult value) => SessionImportState(
        step: SessionImportStep.ready,
        fileName: document.name,
        preview: value,
      ),
    };
  }

  /// Whether the last failure is worth another go with the same file.
  bool get canRetry =>
      _document != null && state.failure is! SessionImportFailure;

  /// Imports the chosen file and returns the session's id, or null when it
  /// failed. [name] names the track or layout the import creates, if any.
  Future<String?> import({String name = ''}) async {
    final PickedDocument? document = _document;
    final ImportResult? preview = state.preview;
    if (document == null || preview == null || state.isBusy) return null;

    // Taken now: `ref` is dead once the sheet is dismissed.
    final Analytics analytics = ref.read(analyticsProvider);
    final SessionStore store = ref.read(sessionStoreProvider);
    final SessionSyncController sessions = ref.read(
      sessionSyncControllerProvider.notifier,
    );
    final TrackSyncController tracks = ref.read(
      trackSyncControllerProvider.notifier,
    );
    final StateController<bool> running = ref.read(
      sessionImportRunningProvider.notifier,
    );

    state = SessionImportState(
      step: SessionImportStep.importing,
      fileName: document.name,
      preview: preview,
    );
    running.state = true;
    try {
      final ImportOutcome outcome = preview.track.outcome;
      final String? given = name.trim().isEmpty ? null : name.trim();
      final Result<ImportResult> result = await ref
          .read(sessionsApiProvider)
          .importFile(
            document.bytes,
            fileName: document.name,
            trackName: outcome == ImportOutcome.newTrack ? given : null,
            layoutName: outcome == ImportOutcome.newLayout ? given : null,
            // With no laps to time, a circuit session would open to nothing. A
            // free drive shows its route and graphs.
            sessionType: outcome == ImportOutcome.none
                ? SessionType.freeDrive
                : null,
          );

      switch (result) {
        case Ok<ImportResult>(
          value: ImportResult(
            session: final ApiSession session?,
            :final ImportTrackResolution track,
          ),
        ):
          analytics.log(const AnalyticsEvent.sessionImported());
          // Written straight away so the summary has a session to open; the syncs
          // bring the rest.
          await store.applyChanges(<ApiSession>[session], const <String>[]);
          unawaited(sessions.sync());
          if (track.outcome.createsTrack) unawaited(tracks.sync());
          return session.id;
        case Ok<ImportResult>():
          const AppFailure failure = UnknownFailure();
          analytics.log(AnalyticsEvent.sessionImportFailed(failure));
          _fail(document, preview, failure);
        case Err<ImportResult>(:final AppFailure failure):
          analytics.log(AnalyticsEvent.sessionImportFailed(failure));
          _fail(document, preview, failure);
      }
      return null;
    } finally {
      running.state = false;
    }
  }

  void _fail(
    PickedDocument document,
    ImportResult preview,
    AppFailure failure,
  ) {
    if (_disposed) return;
    state = SessionImportState(
      step: SessionImportStep.ready,
      fileName: document.name,
      preview: preview,
      failure: failure,
    );
  }
}

final AutoDisposeNotifierProvider<SessionImportController, SessionImportState>
sessionImportControllerProvider =
    AutoDisposeNotifierProvider<SessionImportController, SessionImportState>(
      SessionImportController.new,
      name: 'sessionImport',
    );

/// Whether an import is going up. A file shared meanwhile waits its turn.
///
/// Apart from the controller, which only lives as long as the sheet: an import
/// outlasts a sheet that was dismissed.
final StateProvider<bool> sessionImportRunningProvider = StateProvider<bool>(
  (Ref ref) => false,
  name: 'sessionImportRunning',
);
