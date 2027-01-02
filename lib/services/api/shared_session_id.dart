/// Another driver's session, told from the driver's own by its id.
///
/// The server keeps the two apart: another driver's sessions have their own
/// read-only routes, and everything under `/sessions` is the caller's own. The
/// id says which one is meant wherever it goes, so no screen or provider has to
/// be told, and nothing can ask for the wrong one by forgetting to.
abstract final class SharedSessionId {
  static const String _prefix = 'shared:';

  /// The id used in the app for the shared session the server calls [remote].
  static String of(String remote) => '$_prefix$remote';

  static bool matches(String id) => id.startsWith(_prefix);

  /// What the server calls it. The driver's own ids come back unchanged.
  static String remote(String id) =>
      matches(id) ? id.substring(_prefix.length) : id;
}
