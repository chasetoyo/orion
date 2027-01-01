import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/analytics/analytics_event.dart';
import '../../../services/analytics/analytics_providers.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/api/models/backfill_request.dart';
import '../../../services/api/sessions_api.dart';
import '../../../services/database/database_providers.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/database/recording_store.dart';
import '../../../services/diagnostics/crash_reporter.dart';
import '../../tracks/application/driving_line_backfill_controller.dart';
import 'gear_finder.dart';
import 'session_minimum.dart';
import 'session_recorder.dart';

/// Everything stored locally that hasn't reached the server, newest first.
final StreamProvider<List<RecordedSession>> recordingsProvider =
    StreamProvider<List<RecordedSession>>((Ref ref) {
      return ref.watch(recordingStoreProvider).watchRecordings();
    }, name: 'recordings');

/// How much of a recording has left the phone.
///
/// At 100 the server has the body and is still storing it.
typedef UploadProgress = ({String recordingId, int percent});

/// The upload in flight, or null when nothing is being sent.
final StateProvider<UploadProgress?> uploadProgressProvider =
    StateProvider<UploadProgress?>((Ref ref) => null, name: 'uploadProgress');

/// Uploads finished recordings to Perseus, one at a time.
///
/// Track days have no signal, so a recording normally sits on the device for
/// hours before this gets anywhere. That is the expected path, not an error
/// state.
class RecordingUploadController extends Notifier<bool> {
  RecordingStore get _store => ref.read(recordingStoreProvider);

  SessionsApi get _api => ref.read(sessionsApiProvider);

  /// Driving lines still being saved, one after another: two for the same
  /// layout at once would each find it undrawn.
  Future<void> _drawing = Future<void>.value();

  /// True while a request is in flight.
  @override
  bool build() => false;

  /// Undoes whatever a process death left half-finished, so the next attempt
  /// picks the work up instead of stepping around it.
  ///
  /// Two states outlive the process that wrote them:
  ///
  /// * [RecordingUploadState.recording] — the app died mid-drive. Closing it
  ///   makes its samples uploadable; an interrupted session is a real drive.
  ///   Closed as of its last sample, not as of this launch — a driver who
  ///   force-quits mid-session and reopens the app three days later must not
  ///   have that session report three days of duration. One too short to keep
  ///   is deleted instead: the app died before the driver could be asked.
  /// * [RecordingUploadState.uploading] — the app died mid-request. Nothing
  ///   retries that state and the screen offers no way out of it, so the card
  ///   sits at "uploading" for good. It goes back to pending.
  ///
  /// Re-sending is safe, and not by luck: [BackfillRequest.uploadId] is the
  /// recording's own id, so a payload the server already took comes back as
  /// the session it already made rather than as a second one. That is the same
  /// guarantee [_stateFor] leans on to retry a timeout.
  ///
  /// **Launch only.** It is called before any upload this run could have
  /// started, and the in-flight guard keeps a later caller from reclaiming a
  /// request that is genuinely still going.
  Future<void> recoverInterrupted({DateTime? now}) async {
    if (state) return;

    final List<RecordedSession> interrupted = await _store
        .interruptedRecordings();
    // Not interrupted: still being driven, or waiting for the driver to say
    // whether to keep it.
    final String? current = ref.read(sessionRecorderProvider).recordingId;
    for (final RecordedSession recording in interrupted) {
      if (recording.id == current) continue;
      final List<RecordedSample> samples = await _store.samplesFor(
        recording.id,
      );
      if (isRecordingTooShort(
        recording,
        samples: samples,
        laps: await _store.lapsFor(recording.id),
      )) {
        debugPrint('Orion: dropping ${recording.id}, too short to keep');
        await _store.deleteRecording(recording.id);
        continue;
      }
      // Empty only when the crash landed before the first flush — nothing was
      // ever driven, so there is no better instant than now to close it with.
      final DateTime endedAt = samples.isEmpty
          ? now ?? DateTime.now().toUtc()
          : samples.last.recordedAt;
      await _store.finishRecording(recording.id, endedAt);
    }

    for (final RecordedSession recording in await _store.stalledUploads()) {
      debugPrint('Orion: reclaiming a stalled upload: ${recording.id}');
      await _store.setUploadState(recording.id, RecordingUploadState.pending);
    }
  }

  /// Uploads pending recordings until none are left or one fails, and reports
  /// how many the server accepted.
  ///
  /// The count is what tells a caller whether anything changed server-side and
  /// a session sync is worth running. Zero is the overwhelmingly common answer
  /// — most triggers fire with an empty queue — so it is worth checking before
  /// spending a request.
  ///
  /// Serial on purpose: these payloads are large, so two at once would compete
  /// for the same request budget and make both slower.
  Future<int> uploadPending({AppStrings? strings}) async {
    if (state) return 0;
    state = true;
    int uploaded = 0;
    try {
      RecordedSession? next = await _store.nextPendingUpload();
      while (next != null) {
        if (_isLapless(next)) {
          await _store.deleteRecording(next.id);
          // Not counted: nothing reached the server, so there is no reason to
          // follow this with a session sync.
          next = await _store.nextPendingUpload();
          continue;
        }
        final bool succeeded = await _upload(next, strings: strings);
        if (!succeeded) break;
        uploaded++;
        next = await _store.nextPendingUpload();
      }
    } finally {
      ref.read(uploadProgressProvider.notifier).state = null;
      state = false;
    }
    return uploaded;
  }

  /// Retries a recording the user was asked about.
  ///
  /// The only way out of [RecordingUploadState.failed], which is where an
  /// ambiguous attempt lands. Re-attempting is the user's call because it may
  /// duplicate a session the server already accepted.
  Future<void> retry(String recordingId, {AppStrings? strings}) async {
    final RecordedSession? recording = await _store.recordingById(recordingId);
    if (recording == null || state) return;
    if (_isLapless(recording)) {
      await _store.deleteRecording(recording.id);
      return;
    }

    state = true;
    try {
      await _upload(recording, strings: strings);
    } finally {
      ref.read(uploadProgressProvider.notifier).state = null;
      state = false;
    }
  }

  /// Whether a recording has nothing worth uploading.
  ///
  /// The recorder already drops these as it closes them, so in practice this
  /// only ever catches two things: a recording made before that rule existed,
  /// and one the app died in the middle of, which `recoverInterrupted` closes
  /// long after the recorder's own state has gone. Both would otherwise become
  /// a session with no lap to score.
  ///
  /// `lapCount` excludes the out-lap, matching how the backend scores, so a
  /// drive that only ever left the pits counts as zero here — which is right.
  ///
  /// Only a timed discipline can be lapless. A free drive has no laps by
  /// definition, and its samples are the whole session.
  static bool _isLapless(RecordedSession recording) =>
      recording.sessionType.timesLaps && recording.lapCount < 1;

  /// Gives up on a recording and deletes it.
  Future<void> discard(String recordingId) =>
      _store.deleteRecording(recordingId);

  /// Deletes the local copies of recordings the server has accepted.
  ///
  /// Called once a session sync has succeeded, so the handoff from local
  /// placeholder to real session happens with no gap in between. Deleting is
  /// unconditional rather than checking the row actually came back: the server
  /// acknowledged the upload and we hold its session id, so keeping the
  /// samples locally buys nothing and risks a second upload.
  ///
  /// [only] limits it to recordings uploaded before that sync began. One
  /// accepted while it ran is not in its answer yet.
  Future<void> reapUploaded({Set<String>? only}) async {
    final List<RecordedSession> recordings = await _store
        .watchRecordings()
        .first;
    for (final RecordedSession recording in recordings) {
      if (recording.uploadState == RecordingUploadState.uploaded &&
          (only == null || only.contains(recording.id))) {
        await _store.deleteRecording(recording.id);
      }
    }
  }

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

    // The device's own lap timing, which the server would otherwise guess
    // back out of the sample bounds. Empty for a recording made before these
    // were kept, and for one whose crossings were lost — both upload fine
    // without it, on the terms they always had.
    final List<RecordedLap> laps = await _store.lapsFor(recording.id);

    debugPrint(
      'Orion: uploading ${recording.id}: ${samples.length} samples, '
      '${samples.where((RecordedSample s) => s.obdUpdate).length} with OBD',
    );
    final Result<ApiSession> result = await _api.backfill(
      BackfillRequest.fromRecording(
        recording: recording,
        samples: withGears(samples),
        laps: laps,
        endedAt: DateTime.now().toUtc(),
      ),
      onSendProgress: (int sent, int total) =>
          _reportProgress(recording.id, sent, total),
    );

    switch (result) {
      case Ok<ApiSession>(:final ApiSession value):
        debugPrint('Orion: uploaded ${recording.id} as ${value.id}');
        ref.read(analyticsProvider).log(const AnalyticsEvent.sessionUploaded());
        // Marked, deliberately not deleted. The server has it, but the
        // Sessions list won't until the next sync completes — and a recording
        // deleted now would leave the session existing nowhere at all for the
        // length of a round trip, which on a paddock connection is not a
        // blink. It stays as a "processing" card until the real row lands, and
        // `reapUploaded` clears it then.
        await _store.setUploadState(
          recording.id,
          RecordingUploadState.uploaded,
          remoteSessionId: value.id,
        );

        // The track this was driven on may still be a set of timing lines with
        // no shape. The samples in hand can give it one.
        //
        // After the mark and not waited for: it is a request and a track sync
        // of its own, and on a slow connection the session read as uploading
        // for all of it. A failure leaves the column empty and the next lap on
        // the same layout tries again.
        _drawing = _drawing.then((_) => _draw(recording, samples));
        return true;

      case Err<ApiSession>(:final AppFailure failure):
        _setFailure(recording.id, failure);
        final RecordingUploadState next = _stateFor(failure);
        await _store.setUploadState(
          recording.id,
          next,
          failureMessage: strings == null ? null : failure.describe(strings),
        );
        debugPrint('Orion: backfill failed: $failure');
        // Only the ones that won't fix themselves. A paddock with no signal
        // fails an upload every few minutes.
        if (next == RecordingUploadState.failed) {
          ref
              .read(analyticsProvider)
              .log(AnalyticsEvent.sessionUploadFailed(failure));
          ref
              .read(crashReporterProvider)
              .report(
                failure,
                failure.stackTrace ?? StackTrace.current,
                reason: 'session upload refused',
              );
        }
        return false;
    }
  }

  void _setFailure(String recordingId, AppFailure? failure) {
    ref
        .read(uploadFailuresProvider.notifier)
        .update(
          (Map<String, AppFailure> all) => <String, AppFailure>{
            for (final MapEntry<String, AppFailure> entry in all.entries)
              if (entry.key != recordingId) entry.key: entry.value,
            recordingId: ?failure,
          },
        );
  }

  /// Whole percents only: a large body reports every kilobyte.
  void _reportProgress(String recordingId, int sent, int total) {
    if (total <= 0) return;
    final StateController<UploadProgress?> progress = ref.read(
      uploadProgressProvider.notifier,
    );
    final UploadProgress next = (
      recordingId: recordingId,
      percent: (sent * 100 ~/ total).clamp(0, 100),
    );
    if (progress.state != next) progress.state = next;
  }

  Future<void> _draw(
    RecordedSession recording,
    List<RecordedSample> samples,
  ) async {
    try {
      await ref
          .read(drivingLineBackfillControllerProvider.notifier)
          .backfillFor(recording: recording, samples: samples);
    } catch (error) {
      debugPrint('Orion: driving line backfill failed: $error');
    }
  }

  /// Routes a failure by whether retrying could ever help.
  ///
  /// Timeouts used to be terminal: the request might already have been
  /// accepted, and with no idempotency key an automatic retry was how one
  /// drive became two sessions. Now that every request carries an
  /// [BackfillRequest.uploadId] the server recognises a repeat and returns the
  /// original session, so a timeout is just another transient failure.
  ///
  /// What's left is permanence, and it does not map cleanly onto status
  /// classes:
  ///
  /// * A 401 arrives as [UnauthorizedFailure], never [ServerFailure]. It
  ///   stays pending — the interceptor already refreshed and replayed once, so
  ///   a surviving 401 means the session ended, and this recording should wait
  ///   for the next sign-in rather than demand a tap.
  /// * A 403 arrives as [ForbiddenFailure], and stays pending like a 401: it is
  ///   about the account, not the recording.
  /// * 408 and 429 are 4xx but plainly transient. A rate limit hit with six
  ///   recordings queued must not park all six.
  /// * 413 is the one permanent 4xx worth expecting from a long session, and
  ///   only until chunked upload lands.
  /// * A 400 naming a lap — `lap 3 is unclosed but is not the last lap` and
  ///   its siblings — is permanent in the same way, and means the recorder's
  ///   lap bookkeeping is wrong rather than that the upload was unlucky.
  ///   `BackfillRequest` checks those rules before sending precisely so this
  ///   does not happen; one arriving anyway is a bug, and the server message
  ///   in the log below names it.
  static RecordingUploadState _stateFor(AppFailure failure) {
    if (failure case ServerFailure(:final int statusCode)
        when statusCode >= 400 &&
            statusCode < 500 &&
            statusCode != 408 &&
            statusCode != 429) {
      return RecordingUploadState.failed;
    }
    return RecordingUploadState.pending;
  }
}

/// Why each recording's last upload attempt failed, by recording id.
///
/// Only since the app was opened. It tries again at launch, so an older reason
/// would be about a connection that is gone.
final StateProvider<Map<String, AppFailure>> uploadFailuresProvider =
    StateProvider<Map<String, AppFailure>>(
      (Ref ref) => const <String, AppFailure>{},
      name: 'uploadFailures',
    );

final NotifierProvider<RecordingUploadController, bool>
recordingUploadControllerProvider =
    NotifierProvider<RecordingUploadController, bool>(
      RecordingUploadController.new,
      name: 'recordingUpload',
    );
