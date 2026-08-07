import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:permission_handler/permission_handler.dart' as ph;

import '../../core/units/geo_point.dart';
import '../../core/units/position_fix.dart';
import 'location_service.dart';

/// [LocationService] backed by `package:geolocator`.
///
/// The only file in the app allowed to import it, and — for the one call
/// geolocator cannot make — `package:permission_handler`.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  /// Low accuracy on purpose. This answers "how far is that circuit", where a
  /// few hundred metres of error is invisible, and it lets the platform use a
  /// cached network fix rather than waking the GPS radio.
  static const geo.LocationSettings _coarseSettings = geo.LocationSettings(
    accuracy: geo.LocationAccuracy.low,
    timeLimit: Duration(seconds: 10),
  );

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
  Future<LocationAvailability> requestAlways() async {
    final LocationAvailability current = await availability();
    // Both platforms refuse a cold background prompt. iOS shows nothing at all
    // until "when in use" is held; Android 11+ sends the user to Settings and
    // returns the existing answer. Escalating in order is the only sequence
    // that produces a prompt rather than a silent denial.
    if (current == LocationAvailability.denied) {
      final LocationAvailability foreground = await request();
      if (!foreground.isGranted) return foreground;
    } else if (!current.isGranted) {
      return current;
    }

    // Deliberately not `Geolocator.requestPermission()`, which cannot raise
    // this tier on either platform and left the timer's "Allow location
    // access" button doing visibly nothing:
    //
    // * iOS — geolocator returns the current status untouched the moment
    //   authorization is anything other than not-determined, so a driver
    //   holding "While Using the App" is handed back `whileInUse` without
    //   `requestAlwaysAuthorization` ever being called.
    // * Android — geolocator asks for the manifest's foreground permissions
    //   *alongside* ACCESS_BACKGROUND_LOCATION, and Android 11+ discards a
    //   request that mixes the two outright, prompting for neither.
    //
    // permission_handler asks for the background permission on its own, which
    // is the only shape either platform will act on. It still may not produce
    // a prompt — Android 11+ only accepts the change from the app's settings
    // page — so the answer is re-read rather than assumed, and the caller
    // routes to settings when it did not move.
    await ph.Permission.locationAlways.request();
    return availability();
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
        await geo.Geolocator.getCurrentPosition(
          locationSettings: _coarseSettings,
        ),
      );
    } catch (error) {
      // Timeouts, a revoked permission mid-call, an emulator with no fix. None
      // of it is worth surfacing — the list just sorts alphabetically instead.
      debugPrint('Orion: could not read device location: $error');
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
