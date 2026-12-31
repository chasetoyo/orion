import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/channel_name.dart';

(String, String) read(String recorded) {
  final ChannelName name = ChannelName.of(recorded);
  return (name.short, name.unit);
}

void main() {
  // Names as they appear in real recordings: our adapter, Car Scanner,
  // RaceRender exports, AiM and Porsche loggers.
  const Map<String, (String, String)> names = <String, (String, String)>{
    'Engine RPM': ('RPM', ''),
    'Engine RPM (rpm)': ('RPM', ''),
    'Engine Speed (RPM)': ('RPM', ''),
    'Engine_Speed': ('RPM', ''),
    'Coolant Temp (C)': ('Coolant', '°C'),
    'Engine coolant temperature (℉)': ('Coolant', '°F'),
    'Water_Temp_(Calc)': ('Coolant', ''),
    'Coolant_Temp_C': ('Coolant', '°C'),
    'Engine Oil Temperature': ('Oil temp', '°C'),
    'Engine oil temperature (℉)': ('Oil temp', '°F'),
    'Oil Temperature': ('Oil temp', ''),
    'Oil Press (Calc)': ('Oil press', ''),
    'Intake Air Temp (C)': ('Intake temp', '°C'),
    'Ambient_Temperature': ('Outside temp', ''),
    'Throttle (%)': ('Throttle', '%'),
    'Throttle_Position': ('Throttle', ''),
    'Throttle Position %': ('Throttle', '%'),
    'Throttle_Pedal': ('Pedal', ''),
    'Accelerator Pedal (%)': ('Pedal', '%'),
    'Brake_Position': ('Brake', ''),
    'Brake_Pressure': ('Brake press', ''),
    'braking pressure': ('Brake press', ''),
    'Brake_Pressure_Front': ('Brake press F', ''),
    'steering wheel angle': ('Steering', ''),
    'current gear': ('Gear', ''),
    'Power (from Torque and RPM) (hp)': ('Power', 'hp'),
    'Power (from Torque and RPM)': ('Power', ''),
    'Timing Advance (deg)': ('Timing', '°'),
    'Vehicle acceleration (g)': ('Accel', 'g'),
    'tire pressure front left': ('Tire FL', ''),
    // Not known, so only tidied.
    'Throttle Position C': ('Throttle Position C', ''),
    'TC_Slip': ('TC slip', ''),
    'Gearbox_Temperature_(C)': ('Gearbox temp', '°C'),
    'Knock (cylinder 2)': ('Knock (cylinder 2)', ''),
    '(%)': ('(%)', ''),
    '_': ('_', ''),
  };
  for (final MapEntry<String, (String, String)> entry in names.entries) {
    test('${entry.key} reads as ${entry.value}', () {
      expect(read(entry.key), entry.value);
    });
  }
}
