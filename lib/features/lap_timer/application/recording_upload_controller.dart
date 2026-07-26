import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/models/backfill_request.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/database/recording_store.dart';

/// Everything stored locally that hasn't reached the server, newest first.
final StreamProvider<List<RecordedSession>> recordingsProvider =
    StreamProvider<List<RecordedSession>>((Ref ref) {
      return ref.watch(recordingStoreProvider).watchRecordings();
    }, name: 'recordings');

/// Uploads finished recordings to Perseus, one at a time.
///
/// Track days have no signal, so a recording normally sits on the device for
/// hours before this gets anywhere. That is the expected path, not an error
/// state.
class RecordingUploadController extends Notifier<bool> {
  RecordingStore get _store => ref.read(recordingStoreProvider);

  SessionsApi get _api => ref.read(sessionsApiProvider);

  /// True while a request is in flight.
  @override
  bool build() => false;

  /// Closes any recording a crash left open, so its samples can be uploaded
  /// rather than sitting in a session that never ends.
  Future<void> recoverInterrupted({DateTime? now}) async {
    final List<RecordedSession> interrupted = await _store
        .interruptedRecordings();
    for (final RecordedSession recording in interrupted) {
      await _store.finishRecording(recording.id, now ?? DateTime.now().toUtc());
    }
  }

  /// Uploads pending recordings until none are left or one fails.
  ///
  /// Serial on purpose: these payloads are large and the server processes
  /// them synchronously, so two at once would compete for the same request
  /// budget and make both slower.
  Future<void> uploadPending({AppStrings? strings}) async {
    if (state) return;
    state = true;
    try {
      RecordedSession? next = await _store.nextPendingUpload();
      while (next != null) {
        final bool succeeded = await _upload(next, strings: strings);
        if (!succeeded) return;
        next = await _store.nextPendingUpload();
      }
    } finally {
      state = false;
    }
  }

  /// Retries a recording the user was asked about.
  ///
  /// The only way out of [RecordingUploadState.failed], which is where an
  /// ambiguous attempt lands. Re-attempting is the user's call because it may
  /// duplicate a session the server already accepted.
  Future<void> retry(String recordingId, {AppStrings? strings}) async {
    final RecordedSession? recording = await _store.recordingById(recordingId);
    if (recording == null || state) return;

    state = true;
    try {
      await _upload(recording, strings: strings);
    } finally {
      state = false;
    }
  }

  /// Gives up on a recording and deletes it.
  Future<void> discard(String recordingId) =>
      _store.deleteRecording(recordingId);

  Future<bool> _upload(RecordedSession recording, {AppStrings? strings}) async {
    await _store.setUploadState(recording.id, RecordingUploadState.uploading);

    final List<RecordedSample> samples = await _store.samplesFor(recording.id);
    if (samples.isEmpty) {
      // Nothing happened. The server rejects an empty sample array anyway,
      // and keeping an empty recording around would offer the user a retry
      // that can never succeed.
      await _store.deleteRecording(recording.id);
      return true;
    }

    final Result<ApiSession> result = await _api.backfill(
      BackfillRequest.fromRecording(
        recording: recording,
        samples: samples,
        endedAt: DateTime.now().toUtc(),
      ),
    );

    switch (result) {
      case Ok<ApiSession>(:final ApiSession value):
        await _store.setUploadState(
          recording.id,
          RecordingUploadState.uploaded,
          remoteSessionId: value.id,
        );
        // The session now arrives through the ordinary sessions sync, so the
        // local copy has nothing left to say.
        //
        // No sync is kicked from here. The Sessions tab already syncs when it
        // opens, which is exactly when anyone looks for the session that just
        // uploaded — and firing one from a background upload would leave a
        // request in flight with nothing waiting on it.
        await _store.deleteRecording(recording.id);
        return true;

      case Err<ApiSession>(:final AppFailure failure):
        await _store.setUploadState(
          recording.id,
          _stateFor(failure),
          failureMessage: strings == null ? null : failure.describe(strings),
        );
        debugPrint('RaceLine: backfill failed: $failure');
        return false;
    }
  }

  /// A timeout is the one failure that cannot be retried automatically.
  ///
  /// The request may well have been accepted — the server does its work
  /// before responding, so a slow success and a lost request look identical
  /// from here — and backfill has no idempotency key, so an automatic retry
  /// is how one drive becomes two sessions. Everything else is safely
  /// transient and goes back in the queue.
  static RecordingUploadState _stateFor(AppFailure failure) {
    return failure is TimeoutFailure
        ? RecordingUploadState.failed
        : RecordingUploadState.pending;
  }
}

final NotifierProvider<RecordingUploadController, bool>
recordingUploadControllerProvider =
    NotifierProvider<RecordingUploadController, bool>(
      RecordingUploadController.new,
      name: 'recordingUpload',
    );
