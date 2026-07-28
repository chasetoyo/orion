/// Whether the device appears to have a network.
///
/// **One method, deliberately.** There is no `isOnline()` getter, and adding
/// one would be a mistake: this reports whether a network *interface* is up,
/// not whether Perseus is reachable. Paddock wifi behind a captive portal
/// reports online; some VPN configurations report offline while the device is
/// perfectly reachable.
///
/// The risk is asymmetric. Acting on a false positive costs one failed upload
/// attempt, which lands back in `pending` and is retried — harmless. Gating on
/// a false negative would silently disable uploads for those users forever.
/// So this is a *hint to try now*, never a precondition, and leaving out the
/// getter makes the gating mistake impossible to write.
///
/// The upload attempt is the only honest reachability probe, and it already
/// handles its own failure.
abstract interface class ConnectivityService {
  /// Emits `true` when the device gains a network and `false` when it loses
  /// one. Only the false → true edge is worth acting on.
  ///
  /// Implementations must not emit an initial value on subscription: a
  /// listener wants transitions, and a synthetic "true" at startup would fire
  /// an upload that the app's own start-up path already covers.
  Stream<bool> onOnlineChanged();
}
