import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/units/geo_point.dart';
import 'geolocator_location_service.dart';
import 'location_service.dart';

/// **The swap point.** Overridden in tests with a fake that returns a fixed
/// point, so no widget test ever reaches a platform channel.
final Provider<LocationService> locationServiceProvider =
    Provider<LocationService>(
      (Ref ref) => const GeolocatorLocationService(),
      name: 'locationService',
    );

/// The device's position, or null.
///
/// Deliberately not a `Result`: there is no failure case to report. Location
/// can be missing for half a dozen ordinary reasons — permission not asked for
/// yet, denied, services off, no fix indoors — and every one of them means the
/// same thing to the caller, which is "sort alphabetically instead".
///
/// Re-read on every resume: an app opened at home is still running when its
/// driver reaches the track.
final FutureProvider<GeoPoint?> currentPositionProvider =
    FutureProvider<GeoPoint?>((Ref ref) async {
      final AppLifecycleListener listener = AppLifecycleListener(
        onResume: ref.invalidateSelf,
      );
      ref.onDispose(listener.dispose);
      return ref.watch(locationServiceProvider).current();
    }, name: 'currentPosition');

/// Where the phone last was, or null, for a map to open on while
/// [currentPositionProvider] is still waiting.
///
/// Follows the permission, so a driver who has just allowed it gets a map.
final FutureProvider<GeoPoint?> lastKnownPositionProvider =
    FutureProvider<GeoPoint?>((Ref ref) {
      ref.watch(locationAvailabilityProvider);
      return ref.watch(locationServiceProvider).lastKnown();
    }, name: 'lastKnownPosition');

/// The permission state, for the screens that need to explain themselves.
///
/// Re-read on every resume, because the grant usually happens somewhere we
/// cannot see it. Sending a driver to system settings hands control to the OS:
/// `openAppSettings()` returns the instant the settings app is launched, long
/// before the switch is flipped, and neither platform calls back when it is.
/// Coming back to the app is the only signal there is — without it the screen
/// keeps showing the notice for a permission that has already been granted,
/// which is indistinguishable from the button being broken.
final FutureProvider<LocationAvailability> locationAvailabilityProvider =
    FutureProvider<LocationAvailability>((Ref ref) async {
      final AppLifecycleListener listener = AppLifecycleListener(
        onResume: ref.invalidateSelf,
      );
      ref.onDispose(listener.dispose);
      return ref.watch(locationServiceProvider).availability();
    }, name: 'locationAvailability');
