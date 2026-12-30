import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart' as geo;

import '../../core/units/geo_point.dart';
import '../../core/units/position_fix.dart';
import 'location_service.dart';

/// [LocationService] backed by `package:geolocator`.
///
/// The only file in the app allowed to import it.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  /// Low accuracy on purpose. This answers "how far is that circuit", where a
  /// few hundred metres of error is invisible, and it lets the platform use a
  /// cached network fix rather than waking the GPS radio.
  static const geo.LocationSettings _coarseSettings = geo.LocationSettings(
    accuracy: geo.LocationAccuracy.low,
    timeLimit: Duration(seconds: 10),
  );

  /// How old a cached position can be and still say where the driver is now.
  static const Duration _cacheLifetime = Duration(minutes: 5);

  /// Metres per second to miles per hour. Geolocator reports SI; the API and
  /// the backend's scoring both work in mph.
  static const double _mphPerMetrePerSecond = 2.236936;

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
    geo.Position? cached;
    try {
      if (!(await availability()).isGranted) return null;

      // A recent cached fix is worth more than a fresh one here: it is instant,
      // costs no battery, and the answer barely differs at this scale.
      // Only a recent one, though: an old one is wherever the last drive ended.
      cached = await geo.Geolocator.getLastKnownPosition();
      if (cached != null &&
          DateTime.now().difference(cached.timestamp) < _cacheLifetime) {
        return _toGeoPoint(cached);
      }

      return _toGeoPoint(
        await geo.Geolocator.getCurrentPosition(
          locationSettings: _coarseSettings,
        ),
      );
    } catch (error) {
      // Timeouts, a revoked permission mid-call, an emulator with no fix. None
      // of it is worth surfacing: an old position is still a fair guess, and
      // without one the list just sorts alphabetically instead.
      debugPrint('Orion: could not read device location: $error');
      return cached == null ? null : _toGeoPoint(cached);
    }
  }

  @override
  Future<GeoPoint?> lastKnown() async {
    try {
      if (!(await availability()).isGranted) return null;
      final geo.Position? cached = await geo.Geolocator.getLastKnownPosition();
      return cached == null ? null : _toGeoPoint(cached);
    } catch (error) {
      debugPrint('Orion: could not read the last position: $error');
      return null;
    }
  }

  @override
  Stream<PositionFix> watch() {
    return geo.Geolocator.getPositionStream(
      locationSettings: _streamSettings(),
    ).map(_toFix);
  }

  /// Background recording needs no separate isolate or background-execution
  /// package: geolocator carries an Android foreground service and the iOS
  /// background-location flags itself, which keeps `package:geolocator`
  /// confined to this file exactly as the swappability rule requires.
  ///
  /// Three geolocator defaults are load-bearing here and are relied on rather
  /// than restated, because `avoid_redundant_argument_values` is an analysis
  /// error in this repo. If a future version changes any of them, recording
  /// breaks quietly rather than loudly, so they are worth naming:
  ///
  /// * `distanceFilter: 0` — a car stationary on the grid must still be
  ///   recorded; any filter above zero drops those fixes.
  /// * `allowBackgroundLocationUpdates: true` (Apple) — without it iOS stops
  ///   delivering the moment the screen locks.
  /// * `pauseLocationUpdatesAutomatically: false` (Apple) — iOS otherwise
  ///   decides you have stopped moving and silently ends the trace in a pit
  ///   box.
  static geo.LocationSettings _streamSettings() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return geo.AndroidSettings(
        accuracy: geo.LocationAccuracy.bestForNavigation,
        // A request, not a promise. The platform delivers what the hardware
        // can — 10 Hz from an external receiver, ~1 Hz from a phone.
        intervalDuration: const Duration(milliseconds: 100),
        foregroundNotificationConfig: const geo.ForegroundNotificationConfig(
          notificationTitle: 'Orion is timing your session',
          notificationText: 'Recording lap times and position.',
          enableWakeLock: true,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return geo.AppleSettings(
        accuracy: geo.LocationAccuracy.bestForNavigation,
        // The blue status-bar pill. Not the default, and deliberately on:
        // an app recording your position in the background should say so.
        showBackgroundLocationIndicator: true,
      );
    }
    return const geo.LocationSettings(
      accuracy: geo.LocationAccuracy.bestForNavigation,
    );
  }

  @override
  Future<void> openAppSettings() async {
    await geo.Geolocator.openAppSettings();
  }

  @override
  Future<void> openLocationSettings() async {
    await geo.Geolocator.openLocationSettings();
  }

  GeoPoint _toGeoPoint(geo.Position position) =>
      GeoPoint(latitude: position.latitude, longitude: position.longitude);

  PositionFix _toFix(geo.Position position) {
    // iOS reports -1 as `CLLocation.speed`'s sentinel for "no valid speed
    // this fix" — a routine brief signal wobble, not a car at a standstill.
    // Passed through raw it reads as well under the crossing detector's
    // minimum-speed gate, silently rejecting a flying crossing.
    final double? speedMph = position.speed < 0
        ? null
        : position.speed * _mphPerMetrePerSecond;

    return PositionFix(
      position: _toGeoPoint(position),
      timestamp: position.timestamp.toUtc(),
      accuracyM: position.accuracy,
      altitudeM: position.altitude,
      speedMph: speedMph,
      heading: position.heading,
    );
  }

  LocationAvailability _map(geo.LocationPermission permission) {
    return switch (permission) {
      geo.LocationPermission.always => LocationAvailability.grantedAlways,
      geo.LocationPermission.whileInUse =>
        LocationAvailability.grantedWhileInUse,
      geo.LocationPermission.deniedForever =>
        LocationAvailability.deniedForever,
      geo.LocationPermission.denied ||
      geo.LocationPermission.unableToDetermine => LocationAvailability.denied,
    };
  }
}
