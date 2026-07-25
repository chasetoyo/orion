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
final FutureProvider<GeoPoint?> currentPositionProvider =
    FutureProvider<GeoPoint?>((Ref ref) async {
      return ref.watch(locationServiceProvider).current();
    }, name: 'currentPosition');

/// The permission state, for the screens that need to explain themselves.
final FutureProvider<LocationAvailability> locationAvailabilityProvider =
    FutureProvider<LocationAvailability>((Ref ref) async {
      return ref.watch(locationServiceProvider).availability();
    }, name: 'locationAvailability');
