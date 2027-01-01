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

  static String session(String sessionId) => '$_v1/sessions/$sessionId';

  static String sessionLaps(String sessionId) =>
      '$_v1/sessions/$sessionId/laps';

  static String sessionSamples(String sessionId) =>
      '$_v1/sessions/$sessionId/samples';

  static String sessionSummary(String sessionId) =>
      '$_v1/sessions/$sessionId/summary';

  /// Another scoring run, for a session whose last one failed.
  static String sessionSummaryRetry(String sessionId) =>
      '$_v1/sessions/$sessionId/summary/retry';

  // Session analysis — the time-loss group. Every one of these degrades to an
  // empty collection at a configuration with no geometry rather than failing;
  // [sessionDelta] is the single exception and answers 400, because there is
  // no honest axis to compare two laps on without a racing line.
  static String sessionOpportunities(String sessionId) =>
      '$_v1/sessions/$sessionId/opportunities';

  static String sessionSegments(String sessionId) =>
      '$_v1/sessions/$sessionId/segments';

  static String sessionCorners(String sessionId) =>
      '$_v1/sessions/$sessionId/corners';

  static String sessionDelta(String sessionId) =>
      '$_v1/sessions/$sessionId/delta';

  static String sessionGg(String sessionId) =>
      '$_v1/sessions/$sessionId/analysis/gg';

  static String sessionTrace(String sessionId) =>
      '$_v1/sessions/$sessionId/analysis/trace';

  // Driver history.
  static const String myProgress = '$_v1/me/progress';
  static const String myStats = '$_v1/me/stats';

  // Diagnostics.
  static const String myProblemReports = '$_v1/me/problem-reports';
}
