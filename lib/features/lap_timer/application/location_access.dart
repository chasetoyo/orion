import '../../../services/location/location_service.dart';
import 'session_readiness.dart';

/// Whether [blocker] is about the phone's own receiver rather than a device.
///
/// The distinction decides who can fix it: everything else on [ReadyBlocker]
/// is hardware a driver is sent to a device screen for, and these three are
/// permissions and switches only the platform can hand over.
bool isLocationBlocker(ReadyBlocker? blocker) => switch (blocker) {
  ReadyBlocker.locationPermission ||
  ReadyBlocker.locationSettings ||
  ReadyBlocker.locationService => true,
  _ => false,
};

/// Clears a location blocker the one way that blocker can be cleared.
///
/// Takes the service rather than a `Ref` so it stays a plain function two
/// different layers can call — the pre-flight tile taps it from the timer
/// screen, the phone-GPS sheet from inside a sheet route. **Callers invalidate
/// `locationAvailabilityProvider` afterwards**; nothing here can, and the
/// platform does not call back when a permission changes.
Future<void> clearLocationBlock(
  LocationService service,
  ReadyBlocker blocker,
) async {
  switch (blocker) {
    case ReadyBlocker.locationPermission:
      final LocationAvailability before = await service.availability();
      final LocationAvailability after = await service.requestAlways();
      // A foreground-only grant that survives the escalation means no prompt
      // was shown and none ever will be: Android 11+ only takes the background
      // tier from the app's own settings page, and iOS will not re-ask once
      // Always has been declined once.
      if (after == LocationAvailability.grantedWhileInUse && after == before) {
        await service.openAppSettings();
      }
    case ReadyBlocker.locationSettings:
      await service.openAppSettings();
    case ReadyBlocker.locationService:
      await service.openLocationSettings();
    default:
      return;
  }
}
