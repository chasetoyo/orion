import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart' as geo;

import '../../core/units/geo_point.dart';
import 'location_service.dart';

/// [LocationService] backed by `package:geolocator`.
///
/// The only file in the app allowed to import it.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  /// Low accuracy on purpose. This answers "how far is that circuit", where a
  /// few hundred metres of error is invisible, and it lets the platform use a
  /// cached network fix rather than waking the GPS radio.
  static const geo.LocationSettings _settings = geo.LocationSettings(
    accuracy: geo.LocationAccuracy.low,
    timeLimit: Duration(seconds: 10),
  );

  @override
  Future<LocationAvailability> availability() async {
    if (!await geo.Geolocator.isLocationServiceEnabled()) {
      return LocationAvailability.serviceDisabled;
    }
    return _map(await geo.Geolocator.checkPermission());
  }

  @override
  Future<LocationAvailability> request() async {
    if (!await geo.Geolocator.isLocationServiceEnabled()) {
      return LocationAvailability.serviceDisabled;
    }
    return _map(await geo.Geolocator.requestPermission());
  }

  @override
  Future<GeoPoint?> current() async {
    try {
      if (!(await availability()).isGranted) return null;

      // A recent cached fix is worth more than a fresh one here: it is instant,
      // costs no battery, and the answer barely differs at this scale.
      final geo.Position? cached = await geo.Geolocator.getLastKnownPosition();
      if (cached != null) return _toGeoPoint(cached);

      return _toGeoPoint(
        await geo.Geolocator.getCurrentPosition(locationSettings: _settings),
      );
    } catch (error) {
      // Timeouts, a revoked permission mid-call, an emulator with no fix. None
      // of it is worth surfacing — the list just sorts alphabetically instead.
      debugPrint('RaceLine: could not read device location: $error');
      return null;
    }
  }

  GeoPoint _toGeoPoint(geo.Position position) =>
      GeoPoint(latitude: position.latitude, longitude: position.longitude);

  LocationAvailability _map(geo.LocationPermission permission) {
    return switch (permission) {
      geo.LocationPermission.always ||
      geo.LocationPermission.whileInUse => LocationAvailability.granted,
      geo.LocationPermission.deniedForever =>
        LocationAvailability.deniedForever,
      geo.LocationPermission.denied ||
      geo.LocationPermission.unableToDetermine => LocationAvailability.denied,
    };
  }
}
