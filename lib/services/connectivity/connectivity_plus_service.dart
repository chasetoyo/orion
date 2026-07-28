import 'package:connectivity_plus/connectivity_plus.dart';

import 'connectivity_service.dart';

/// [ConnectivityService] backed by `connectivity_plus`.
///
/// **The only file in the app allowed to import that package.** Replacing it
/// means writing one new class and changing one line in
/// `connectivity_providers.dart`.
class ConnectivityPlusService implements ConnectivityService {
  const ConnectivityPlusService();

  @override
  Stream<bool> onOnlineChanged() {
    return Connectivity().onConnectivityChanged
        .map(_isOnline)
        // The platform re-reports the same state on unrelated changes — a wifi
        // network swap, a VPN coming up — and each of those would otherwise
        // read as a fresh chance to upload. Only transitions matter.
        .distinct();
  }

  /// Online means *some* interface is up.
  ///
  /// The platform returns a list because a device can hold several at once;
  /// `none` is the only member that means no network, and it arrives alone.
  static bool _isOnline(List<ConnectivityResult> results) {
    return results.isNotEmpty &&
        results.any(
          (ConnectivityResult result) => result != ConnectivityResult.none,
        );
  }
}
