/// Opens a URL outside the app.
///
/// Behind an interface for the same reason as auth, http and location: the
/// vendor package is importable only under `services/links/`, and a widget
/// test must never reach a platform channel to open a browser.
abstract interface class LinkService {
  /// Opens [url] in an external browser or handler.
  ///
  /// Returns whether the platform reported a launch. No [Result] here —
  /// there is nothing to recover, just an outcome to tell the user about.
  Future<bool> open(Uri url);
}
