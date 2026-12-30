/// Rate-limits a manual pull-to-refresh so a user yanking the list
/// repeatedly can't hammer the backend.
///
/// Feature-agnostic on purpose: both `TrackSyncController` and
/// `SessionSyncController` hold one of these rather than reimplementing the
/// same cooldown logic twice.
class ManualRefreshThrottle {
  ManualRefreshThrottle({
    this.cooldown = const Duration(seconds: 20),
    this.retryCooldown = const Duration(seconds: 3),
  });

  /// 20 seconds: long enough that a user yanking the list three times in five
  /// seconds can't triple the summary-fetch fan-out a sync can trigger, short
  /// enough that someone who waits a moment for new data doesn't feel
  /// throttled. A constructor parameter rather than a constant, so a future
  /// caller can tune it without touching this class.
  final Duration cooldown;

  /// The wait when the last refresh failed. The message on screen says to try
  /// again, so that has to work, but not as fast as someone can pull.
  final Duration retryCooldown;

  DateTime? _lastAdmittedAt;

  /// True if this call may go on to hit the network; false means the caller
  /// should fake it instead.
  ///
  /// The cooldown is measured from the last *admitted* call, not the last
  /// attempt — a denied call leaves the clock untouched. That matters: if a
  /// denial also moved the clock forward, three rapid pulls would each push
  /// the next real sync further out, and an impatient user could keep the
  /// list permanently stale by pulling often enough. Instead the next real
  /// sync is always available exactly [cooldown] after the last one that
  /// actually ran, no matter how many denied attempts happened in between.
  bool admit(DateTime now, {bool lastFailed = false}) {
    final Duration cooldown = lastFailed ? retryCooldown : this.cooldown;
    final DateTime? last = _lastAdmittedAt;
    if (last != null && now.difference(last) < cooldown) return false;
    _lastAdmittedAt = now;
    return true;
  }
}
