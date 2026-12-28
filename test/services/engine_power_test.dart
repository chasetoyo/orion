import 'package:flutter_test/flutter_test.dart';
import 'package:orion/services/obd/engine_power.dart';

void main() {
  test('works power out from torque and engine speed', () {
    final Map<String, double> values = withEnginePower(const <String, double>{
      'Engine RPM': 7000,
      'Engine Torque (%)': 92,
      'Reference Torque (Nm)': 250,
    });
    // 230 Nm at 7000 rpm is 168.6 kW.
    expect(values[enginePowerChannel], closeTo(226.1, 0.1));
  });

  test('is absent when the car does not report torque', () {
    const Map<String, double> values = <String, double>{'Engine RPM': 7000};
    expect(withEnginePower(values), values);
  });
}
