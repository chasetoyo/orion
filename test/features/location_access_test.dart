import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/tracks/application/location_access_controller.dart';
import 'package:orion/services/location/location_providers.dart';
import 'package:orion/services/location/location_service.dart';

import '../support/fake_track_store.dart';

ProviderContainer _container(FakeLocationService location) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[locationServiceProvider.overrideWithValue(location)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  // `locationAvailabilityProvider` registers an AppLifecycleListener so a
  // permission granted over in system settings is picked up on the way back,
  // and that needs a binding even in a container-only test.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('opening the track list', () {
    test('asks when the answer can still change', () async {
      // The bug this exists for: the distance sort has always been the
      // default, and nothing outside the lap timer ever asked for a position.
      final FakeLocationService location = FakeLocationService(
        state: LocationAvailability.denied,
      );
      final ProviderContainer container = _container(location);

      await container
          .read(locationAccessControllerProvider.notifier)
          .requestIfUnasked();

      expect(location.requestCount, 1);
    });

    test('says nothing when permission is already held', () async {
      final FakeLocationService location = FakeLocationService(
        state: LocationAvailability.grantedWhileInUse,
      );
      final ProviderContainer container = _container(location);

      await container
          .read(locationAccessControllerProvider.notifier)
          .requestIfUnasked();

      // While-in-use is everything a distance sort needs. Escalating to the
      // always-on tier here would put the scarier prompt in front of someone
      // who only opened a track list.
      expect(location.requestCount, 0);
      expect(location.didRequestAlways, isFalse);
    });

    test('does not re-prompt someone who already refused', () async {
      // A tab that asks on every visit is how an app gets denied for good.
      final FakeLocationService location = FakeLocationService(
        state: LocationAvailability.deniedForever,
      );
      final ProviderContainer container = _container(location);

      await container
          .read(locationAccessControllerProvider.notifier)
          .requestIfUnasked();

      expect(location.requestCount, 0);
      expect(location.didOpenAppSettings, isFalse);
    });
  });

  group('the notice button', () {
    test('raises the prompt, and the list gets its position', () async {
      final FakeLocationService location =
          FakeLocationService(state: LocationAvailability.denied)
            ..grantOnRequest = LocationAvailability.grantedWhileInUse
            ..positionOnGrant = const GeoPoint(latitude: 39.2, longitude: -78);
      final ProviderContainer container = _container(location);

      // Read once so there is a cached null to invalidate — the state the
      // screen is actually in when the notice is showing.
      expect(await container.read(currentPositionProvider.future), isNull);

      await container.read(locationAccessControllerProvider.notifier).request();

      expect(location.requestCount, 1);
      // The half that was missing: without the invalidate the list keeps the
      // alphabetical order it fell back to and the notice keeps saying
      // location is unavailable, so the button reads as broken.
      expect(await container.read(currentPositionProvider.future), isNotNull);
      expect(
        await container.read(locationAvailabilityProvider.future),
        LocationAvailability.grantedWhileInUse,
      );
    });

    test('goes to app settings once the OS will not prompt again', () async {
      final FakeLocationService location = FakeLocationService(
        state: LocationAvailability.deniedForever,
      );
      final ProviderContainer container = _container(location);

      await container.read(locationAccessControllerProvider.notifier).request();

      // Never a no-op: a driver who taps and sees nothing happen has been told
      // the feature is broken.
      expect(location.didOpenAppSettings, isTrue);
      expect(location.requestCount, 0);
    });

    test('goes to location settings when the service itself is off', () async {
      final FakeLocationService location = FakeLocationService(
        state: LocationAvailability.serviceDisabled,
      );
      final ProviderContainer container = _container(location);

      await container.read(locationAccessControllerProvider.notifier).request();

      // A per-app permission screen cannot fix the master switch.
      expect(location.didOpenLocationSettings, isTrue);
      expect(location.didOpenAppSettings, isFalse);
    });
  });
}
