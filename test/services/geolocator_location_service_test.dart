import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/services/location/geolocator_location_service.dart';

/// The cached position's age decides whether the phone is asked again: a
/// driver who opened the app at home must not still be there at the track.
void main() {
  final TestWidgetsFlutterBinding binding =
      TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel(
    'flutter.baseflow.com/geolocator',
  );

  Map<String, Object?> position(double latitude, Duration age) =>
      <String, Object?>{
        'latitude': latitude,
        'longitude': -156.45,
        'timestamp': DateTime.now().subtract(age).millisecondsSinceEpoch,
      };

  void phone({required Duration cachedAge, required bool hasSignal}) {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      MethodCall call,
    ) async {
      return switch (call.method) {
        'isLocationServiceEnabled' => true,
        'checkPermission' => 3,
        'getLastKnownPosition' => position(1, cachedAge),
        'getCurrentPosition' =>
          hasSignal
              ? position(2, Duration.zero)
              : throw PlatformException(code: 'LOCATION_UPDATE_FAILURE'),
        _ => null,
      };
    });
  }

  tearDown(
    () =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
  );

  Future<double?> latitude() async {
    final GeoPoint? point = await const GeolocatorLocationService().current();
    return point?.latitude;
  }

  test('a recent cached position is used as it is', () async {
    phone(cachedAge: const Duration(minutes: 1), hasSignal: true);
    expect(await latitude(), 1);
  });

  test('an old one is read again', () async {
    phone(cachedAge: const Duration(hours: 2), hasSignal: true);
    expect(await latitude(), 2);
  });

  test('an old one still beats nothing when there is no signal', () async {
    phone(cachedAge: const Duration(hours: 2), hasSignal: false);
    expect(await latitude(), 1);
  });
}
