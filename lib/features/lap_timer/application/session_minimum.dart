import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../core/units/position_fix.dart';
import '../../../services/api/models/api_session.dart';
import '../../../services/database/recorded_session.dart';
import 'drive_trail.dart';

/// Anything shorter is a mistaken Start, or a check that the timer works.
///
/// Time rather than samples: a RaceBox records twenty-five times as many a
/// second as a phone.
const Duration minimumSessionLength = Duration(seconds: 30);

/// Catches the other kind: Start pressed, and the car left in the paddock.
const Distance minimumSessionDistance = Distance.fromMetres(200);

/// Whether a session holds too little driving to keep without asking.
///
/// A completed lap always counts, and so does a drag run or a hill climb: those
/// are over in seconds by design.
bool isTooShortToKeep({
  required SessionType type,
  required int completedLaps,
  required Duration length,
  required Distance distance,
}) {
  if (type == SessionType.drag || type == SessionType.hillClimb) return false;
  if (completedLaps > 0) return false;
  return length < minimumSessionLength ||
      distance.metres < minimumSessionDistance.metres;
}

/// The same question about a recording read back from the phone.
bool isRecordingTooShort(
  RecordedSession recording, {
  required List<RecordedSample> samples,
  required List<RecordedLap> laps,
}) {
  if (samples.isEmpty) return false;
  final DriveTrail trail = DriveTrail();
  for (final RecordedSample sample in samples) {
    trail.add(
      PositionFix(
        position: GeoPoint(latitude: sample.lat, longitude: sample.lng),
        timestamp: sample.recordedAt,
        accuracyM: sample.accuracyM,
        // Zero is also how a missing speed is stored, and taking that for
        // parked would throw away a real drive.
        speedMph: sample.speedMph == 0 ? null : sample.speedMph,
      ),
    );
  }
  return isTooShortToKeep(
    type: recording.sessionType,
    completedLaps: laps
        .where((RecordedLap lap) => lap.lapNumber > 0 && lap.isClosed)
        .length,
    length: samples.last.recordedAt.difference(recording.startedAt),
    distance: trail.distance,
  );
}
