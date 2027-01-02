import 'shared_session_id.dart';

/// Perseus route paths, relative to `AppConfig.apiBaseUrl`.
///
/// Kept in one place so a version bump or a rename is a single edit. Mirrors
/// `docs/swagger.json` in the Perseus repo.
abstract final class ApiEndpoints {
  static const String _v1 = '/api/v1';

  // Diagnostics — unauthenticated.
  static const String health = '/health';
  static const String version = '/version';

  // Users.
  static const String currentUser = '$_v1/users/me';
  static const String users = '$_v1/users';

  static String user(String id) => '$_v1/users/$id';

  // Profiles.
  static const String profile = '$_v1/profile';
  static const String profilePhoto = '$_v1/profile/photo';

  static String profileOf(String userId) => '$_v1/profiles/$userId';

  static String profilePhotoOf(String userId) => '$_v1/profiles/$userId/photo';

  // Tracks.
  static const String tracks = '$_v1/tracks';
  static const String trackIds = '$_v1/tracks/ids';

  static String track(String trackId) => '$_v1/tracks/$trackId';

  static String trackConfigs(String trackId) => '$_v1/tracks/$trackId/configs';

  static String trackConfig(String trackId, String configId) =>
      '$_v1/tracks/$trackId/configs/$configId';

  // Devices.
  static const String devices = '$_v1/devices';

  static String device(String deviceId) => '$_v1/devices/$deviceId';

  // Telemetry.
  static const String sessions = '$_v1/sessions';

  /// Sessions created, changed or deleted since a cursor — the incremental
  /// half of session sync.
  static const String sessionChanges = '$_v1/sessions/changes';
  static const String sessionBackfill = '$_v1/sessions/backfill';
  static const String sessionImport = '$_v1/sessions/import';

  /// Where a session is read from: another driver's has routes of its own, which
  /// can't change anything.
  static String _readable(String sessionId) =>
      SharedSessionId.matches(sessionId)
      ? sharedSession(SharedSessionId.remote(sessionId))
      : session(sessionId);

  static String session(String sessionId) => '$_v1/sessions/$sessionId';

  static String sessionLaps(String sessionId) => '${_readable(sessionId)}/laps';

  static String sessionSamples(String sessionId) =>
      '${_readable(sessionId)}/samples';

  static String sessionSummary(String sessionId) =>
      '${_readable(sessionId)}/summary';

  /// Another scoring run, for a session whose last one failed.
  static String sessionSummaryRetry(String sessionId) =>
      '$_v1/sessions/$sessionId/summary/retry';

  // Session analysis — the time-loss group. Every one of these degrades to an
  // empty collection at a configuration with no geometry rather than failing;
  // [sessionDelta] is the single exception and answers 400, because there is
  // no honest axis to compare two laps on without a racing line.
  static String sessionOpportunities(String sessionId) =>
      '${_readable(sessionId)}/opportunities';

  static String sessionSegments(String sessionId) =>
      '${_readable(sessionId)}/segments';

  static String sessionCorners(String sessionId) =>
      '${_readable(sessionId)}/corners';

  static String sessionDelta(String sessionId) =>
      '${_readable(sessionId)}/delta';

  static String sessionGg(String sessionId) =>
      '${_readable(sessionId)}/analysis/gg';

  static String sessionTrace(String sessionId) =>
      '${_readable(sessionId)}/analysis/trace';

  // Driver history.
  static const String myProgress = '$_v1/me/progress';
  static const String myStats = '$_v1/me/stats';

  // Other drivers.
  static const String drivers = '$_v1/drivers';

  static String driver(String driverId) => '$drivers/$driverId';

  static String driverPhoto(String driverId) => '${driver(driverId)}/photo';

  static String driverSessions(String driverId) =>
      '${driver(driverId)}/sessions';

  static String driverFollow(String driverId) => '${driver(driverId)}/follow';

  static String driverBlock(String driverId) => '${driver(driverId)}/block';

  static const String mySocial = '$_v1/me/social';
  static const String myFollowing = '$_v1/me/following';
  static const String myFollowers = '$_v1/me/followers';
  static const String myFollowRequests = '$_v1/me/follow-requests';
  static const String myBlocks = '$_v1/me/blocks';

  static String myFollower(String driverId) => '$myFollowers/$driverId';

  static String myFollowRequest(String driverId) =>
      '$myFollowRequests/$driverId';

  static String sessionVisibility(String sessionId) =>
      '${session(sessionId)}/visibility';

  static String sessionShares(String sessionId) =>
      '${session(sessionId)}/shares';

  static String sessionShare(String sessionId, String driverId) =>
      '${sessionShares(sessionId)}/$driverId';

  static const String sharedSessions = '$_v1/shared/sessions';

  static String sharedSession(String sessionId) => '$sharedSessions/$sessionId';

  // Diagnostics.
  static const String myProblemReports = '$_v1/me/problem-reports';
}
