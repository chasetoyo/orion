/// Keeps the display from sleeping.
///
/// Behind an interface for the same reason as auth, http and location: the
/// vendor package is importable only under `services/screen/`, and a widget
/// test must never reach a platform channel to open a screen that happens to
/// hold the screen awake.
///
/// Implementations never throw. Failing to hold a wakelock is a cosmetic
/// disappointment — the screen dims — not something worth interrupting a
/// running session over, so there is no [Result] here.
abstract interface class ScreenWakeService {
  /// Requests that the display stay lit.
  Future<void> enable();

  /// Releases the request. Must be safe to call when nothing was held.
  Future<void> disable();
}
