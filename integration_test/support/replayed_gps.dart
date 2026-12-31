import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:orion/core/units/position_fix.dart';

import '../../test/support/fake_track_store.dart';
import 'test_circuit.dart';

const double _mphPerMps = 2.236936;

/// The drive as the phone's own receiver would report it, given straight to
/// the app in place of the platform's location service.
FakeLocationService replayedPhone(DriveClock clock, {required int hz}) {
  return FakeLocationService(
    position: clock.drive.parked.position,
    fixes: Stream<PositionFix>.multi((
      MultiStreamController<PositionFix> listener,
    ) {
      void send() {
        final CarState car = clock.car;
        listener.add(
          PositionFix(
            position: car.position,
            timestamp: DateTime.now().toUtc(),
            accuracyM: 4,
            altitudeM: 200,
            speedMph: car.speedMps * _mphPerMps,
            heading: car.headingDegrees,
          ),
        );
      }

      send();
      final Timer timer = Timer.periodic(
        Duration(milliseconds: 1000 ~/ hz),
        (_) => send(),
      );
      listener.onCancel = timer.cancel;
    }),
  );
}

/// Moves the Android emulator itself, so the drive arrives through Android's
/// location service and the real `GeolocatorLocationService`.
///
/// Talks to the emulator's console, which listens on the host machine's
/// loopback: 10.0.2.2 from in here. The console wants a password unless the
/// host's `~/.emulator_console_auth_token` was empty when the emulator started.
///
/// Android's emulator hangs, and then restarts, if the app stops listening for
/// positions at the moment one is being delivered. So [pause] before anything
/// that makes the app stop or restart its receiver, and positions are sent only
/// once a second until the car sets off.
class EmulatorGps {
  EmulatorGps._(this._console, this._clock);

  static const int _port = int.fromEnvironment(
    'E2E_EMULATOR_CONSOLE_PORT',
    defaultValue: 5554,
  );
  static const double _knotsPerMps = 1.943844;

  final Socket _console;
  final DriveClock _clock;
  Timer? _timer;

  static Future<EmulatorGps> start(DriveClock clock) async {
    final Socket console = await Socket.connect(
      '10.0.2.2',
      _port,
      timeout: const Duration(seconds: 10),
    );
    final StringBuffer heard = StringBuffer();
    console.listen(
      (List<int> bytes) => heard.write(utf8.decode(bytes)),
      onError: (Object _) {},
    );
    final EmulatorGps gps = EmulatorGps._(console, clock).._send();
    await Future<void>.delayed(const Duration(seconds: 1));
    if (heard.toString().contains('KO')) {
      console.destroy();
      throw StateError('The emulator console refused a position: $heard');
    }
    gps._sendEvery(const Duration(seconds: 1));
    return gps;
  }

  void _sendEvery(Duration interval) {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => _send());
  }

  /// Stops sending, and waits for the last position to be delivered.
  Future<void> pause() async {
    _timer?.cancel();
    await Future<void>.delayed(const Duration(seconds: 1));
  }

  /// Sends often enough to follow a moving car.
  void drive() => _sendEvery(const Duration(milliseconds: 200));

  void _send() {
    final CarState car = _clock.car;
    // geo fix <longitude> <latitude> <altitude> <satellites> <knots>
    _console.write(
      'geo fix ${car.position.longitude.toStringAsFixed(7)} '
      '${car.position.latitude.toStringAsFixed(7)} 200 12 '
      '${(car.speedMps * _knotsPerMps).toStringAsFixed(2)}\r\n',
    );
  }

  void stop() {
    _timer?.cancel();
    _console.destroy();
  }
}
