import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/obd/derived_channels.dart';

void main() {
  test('works power out from torque and engine speed', () {
    final Map<String, double> values =
        withDerivedChannels(const <String, double>{
          'Engine RPM': 7000,
          'Engine Torque (%)': 92,
          'Reference Torque (Nm)': 250,
          'MAF (g/s)': 170,
        });
    // 230 Nm at 7000 rpm is 168.6 kW.
    expect(values[enginePowerChannel], closeTo(226.1, 0.1));
  });

  test('falls back to airflow once torque is not coming', () {
    const Map<String, double> values = <String, double>{'MAF (g/s)': 180};
    expect(
      withDerivedChannels(
        values,
        torqueExpected: true,
      ).containsKey(enginePowerChannel),
      isFalse,
    );
    expect(withDerivedChannels(values)[enginePowerChannel], 225);
  });

  test('boost is manifold pressure over the air outside', () {
    final Map<String, double> values = withDerivedChannels(
      const <String, double>{
        'Manifold Pressure (kPa)': 200,
        'Barometric Pressure (kPa)': 100,
      },
    );
    expect(values[boostChannel], closeTo(14.5, 0.01));
  });

  test('adds nothing the car gave no grounds for', () {
    const Map<String, double> values = <String, double>{
      'Engine RPM': 7000,
      'Manifold Pressure (kPa)': 90,
    };
    expect(withDerivedChannels(values), values);
  });

  test('a channel of the driver\'s own keeps its reading', () {
    final Map<String, double> values =
        withDerivedChannels(const <String, double>{
          'Boost (psi)': 9,
          'Manifold Pressure (kPa)': 200,
          'Barometric Pressure (kPa)': 100,
        });
    expect(values[boostChannel], 9);
  });

  test('torque is expected until the car refuses it', () {
    const List<String> polled = <String>['Engine Torque (%)'];
    expect(expectsTorque(polled, const <String>[]), isTrue);
    expect(expectsTorque(polled, polled), isFalse);
    expect(expectsTorque(const <String>[], const <String>[]), isFalse);
  });
}
