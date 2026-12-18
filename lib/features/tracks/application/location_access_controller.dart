import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/location/location_providers.dart';
import '../../../services/location/location_service.dart';

/// Gets the track list the position it needs to sort by distance.
///
/// The distance sort has been the default since it shipped, and it silently
/// did nothing: `LocationService.current()` returns null unless permission is
/// already held, and **nothing in the app ever asked for it** outside the lap
/// timer. A driver who never opened the timer got an alphabetical list under a
/// heading that said "Nearest", with an explanation buried in the filter sheet
/// and no way to act on it.
///
/// Foreground access only. Sorting a list wants
/// [LocationAvailability.grantedWhileInUse]; the always-on tier is the timer's
/// to ask for, when a session is about to run with the screen off, and asking
/// for it here would put the scarier of the two prompts in front of someone who
/// only opened a track list.
class LocationAccessController extends AutoDisposeNotifier<bool> {
  LocationService get _location => ref.read(locationServiceProvider);

  /// True while a prompt is up, so a tap on the notice cannot stack a second
  /// one behind the first.
  @override
  bool build() => false;

  /// Asks once, on the way in, and only when asking can still change the
  /// answer.
  ///
  /// Silent otherwise. A driver who said no, or who has location services off
  /// entirely, must not be re-prompted every time they open a tab — that is
  /// how an app trains someone to deny it permanently.
  Future<void> requestIfUnasked() async {
    if (state) return;
    final LocationAvailability availability = await _location.availability();
    if (availability != LocationAvailability.denied) return;
    await request();
  }

  /// The explicit ask, behind the notice's button.
  ///
  /// Routes to system settings when the OS will no longer show a prompt, so
  /// the button is never a no-op: a driver who taps "Allow" and sees nothing
  /// happen has been told the feature is broken.
  Future<void> request() async {
    if (state) return;
    state = true;
    try {
      final LocationAvailability current = await _location.availability();
      switch (current) {
        case LocationAvailability.denied:
        case LocationAvailability.grantedWhileInUse:
        case LocationAvailability.grantedAlways:
          await _location.request();
        case LocationAvailability.serviceDisabled:
          await _location.openLocationSettings();
        case LocationAvailability.deniedForever:
          await _location.openAppSettings();
      }
    } finally {
      state = false;
    }

    // Both are cached futures over a value that just changed underneath them.
    // Without this the list keeps the alphabetical order it fell back to and
    // the notice keeps saying location is unavailable, which is exactly the
    // "nothing happened" the button exists to avoid.
    ref
      ..invalidate(locationAvailabilityProvider)
      ..invalidate(currentPositionProvider);
  }
}

final AutoDisposeNotifierProvider<LocationAccessController, bool>
locationAccessControllerProvider =
    AutoDisposeNotifierProvider<LocationAccessController, bool>(
      LocationAccessController.new,
      name: 'locationAccess',
    );

/// Asks for foreground location once, when the signed-in shell first builds.
///
/// The Timer tab is the first screen and its nearest-track card needs a
/// position, but the only prompt lived on the Tracks tab, so the card sat empty
/// until the driver happened to visit it. The listen keeps the autoDispose
/// controller alive until the prompt has been answered.
final Provider<void> launchLocationRequestProvider = Provider<void>((Ref ref) {
  ref.listen<bool>(locationAccessControllerProvider, (bool? _, bool _) {});
  Future<void>.microtask(
    ref.read(locationAccessControllerProvider.notifier).requestIfUnasked,
  );
}, name: 'launchLocationRequest');
