import '../api/models/api_session.dart';
import 'recorded_session.dart';

/// Local persistence for sessions recorded on this device.
///
/// Separate from [SessionStore] on purpose: that one caches server-owned rows
/// and may be rebuilt at will, this one holds the only copy of a drive. The
/// two never share a table.
///
/// Same rule as everywhere else: `package:drift` is importable only under
/// `services/database/drift/`, so features take this interface and tests run
/// against an in-memory implementation.
abstract interface class RecordingStore {
  /// Opens a recording and returns its local id.
  Future<String> startRecording({
    required String id,
    required String? trackConfigId,
    required SessionType sessionType,
    required DateTime startedAt,
  });

  /// Appends a batch of fixes.
  ///
  /// Called with whatever has accumulated since the last flush rather than
  /// once per fix: at 10 Hz a write per sample would keep the disk busy for
  /// the whole session, and batching bounds a crash's cost to the flush
  /// interval instead of losing everything.
  Future<void> appendSamples(String recordingId, List<RecordedSample> samples);

  /// Opens a lap at [startedAt] — the moment the timer was armed for lap 0,
  /// the interpolated crossing instant for every lap after it.
  ///
  /// Idempotent on [lapNumber]: re-opening a lap moves its start rather than
  /// adding a second row, because two rows for one lap is a 400 that rejects
  /// the whole upload.
  Future<void> openLap(
    String recordingId, {
    required int lapNumber,
    required DateTime startedAt,
  });

  /// Closes a lap the car has driven across the line to finish.
  ///
  /// [durationMs] is the interval the timer measured and the driver was shown,
  /// not a subtraction for someone to redo later, and it must be positive —
  /// the server rejects a lap claiming to have taken no time.
  ///
  /// **Never called for a lap that merely stopped recording.** An unclosed lap
  /// is the whole point of this table; see [RecordedLap.endedAt].
  Future<void> closeLap(
    String recordingId, {
    required int lapNumber,
    required DateTime endedAt,
    required int durationMs,
  });

  /// Every lap of a recording, ascending by lap number.
  ///
  /// Empty for a recording made before this was kept, which is a real state
  /// and not an error: that session uploads without lap timing, exactly as it
  /// would have then.
  Future<List<RecordedLap>> lapsFor(String recordingId);

  /// Marks a recording finished and ready to upload.
  ///
  /// Deliberately does **not** close the lap that was running. A session ends
  /// when the driver stops recording; a lap ends when the car crosses the
  /// line, and conflating the two is what makes an in-lap look like the
  /// quickest lap of the day.
  Future<void> finishRecording(String recordingId, DateTime endedAt);

  /// Files a recording under a different discipline than it was started as.
  Future<void> setSessionType(String recordingId, SessionType type);

  Future<void> setUploadState(
    String recordingId,
    RecordingUploadState state, {
    String? remoteSessionId,
    String? failureMessage,
  });

  /// Every recording that still exists locally, newest first.
  Stream<List<RecordedSession>> watchRecordings();

  Future<RecordedSession?> recordingById(String id);

  /// The next recording eligible for an automatic upload attempt, or null.
  ///
  /// Excludes [RecordingUploadState.failed] — a recording only reaches that
  /// state when the server rejected it in a way that retrying cannot fix, so
  /// re-sending it would fail identically forever.
  Future<RecordedSession?> nextPendingUpload();

  /// Every sample, ordered by [RecordedSample.recordedAt] ascending.
  ///
  /// The ordering is not a convenience: the server takes each lap's start time
  /// from whichever sample for that lap appears **first in the uploaded
  /// array**, so an unsorted payload silently produces wrong lap durations.
  Future<List<RecordedSample>> samplesFor(String recordingId);

  /// Deletes a recording and its samples. Called once the server has the
  /// session, after which the local copy has nothing left to say.
  Future<void> deleteRecording(String recordingId);

  /// Recordings left open by a crash, so they can be closed and uploaded
  /// rather than growing forever.
  Future<List<RecordedSession>> interruptedRecordings();

  /// Recordings whose row still claims a request is in flight.
  ///
  /// No request survives the process, so on a fresh launch this state is
  /// always a lie — the app was force-stopped, or killed for memory, while a
  /// backfill was going out. A session's payload is large and a paddock
  /// connection is slow, so the window is minutes wide and lands exactly when
  /// a driver is most likely to put the phone away.
  ///
  /// They are not [RecordingUploadState.pending], so nothing retries them, and
  /// not [RecordingUploadState.failed], so the screen offers no way out
  /// either: the card reads "uploading" forever and the drive never arrives.
  Future<List<RecordedSession>> stalledUploads();
}
