/// Per-request timeouts for the calls the client's default is wrong for.
///
/// `AppConfig.receiveTimeout` is five seconds, which is the right answer for
/// the small JSON documents that make up almost every call: a driver on a
/// paddock's one bar of signal is better told quickly that it didn't work,
/// especially when the screen behind the attempt has a cache to fall back on.
///
/// A handful of endpoints are not that. They page through a season of laps or
/// a whole catalog of tracks, and the server is still assembling the answer
/// well past the five seconds an ordinary call gets. Those ask for [bulk] per
/// request rather than pushing the ceiling up for everybody.
abstract final class ApiTimeouts {
  /// For list endpoints that return a page of many rows.
  ///
  /// Thirty seconds — the old global default, kept exactly where it earned its
  /// keep. A full track catalog or a hundred sessions with their summaries is
  /// a real amount of work for Perseus, and timing that out means a sync that
  /// never completes rather than a spinner that resolves late.
  ///
  /// Also for the profile photo, which is a file rather than a document.
  static const Duration bulk = Duration(seconds: 30);
}
