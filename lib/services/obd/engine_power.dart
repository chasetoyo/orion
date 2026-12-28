/// Recorded alongside the channels it is worked out from.
const String enginePowerChannel = 'Engine Power (hp)';

/// Newton metres times revolutions per minute, per mechanical horsepower.
const double _nmRpmPerHp = 7120.9;

/// [values] with engine power added, when the car reports its torque.
///
/// This is the engine computer's own torque estimate, at the crank. It knows
/// nothing of a tune or of what the gearbox loses on the way to the wheels.
Map<String, double> withEnginePower(Map<String, double> values) {
  final double? rpm = values['Engine RPM'];
  final double? torque = values['Engine Torque (%)'];
  final double? reference = values['Reference Torque (Nm)'];
  if (rpm == null || torque == null || reference == null) return values;
  return <String, double>{
    ...values,
    enginePowerChannel: rpm * reference * torque / 100 / _nmRpmPerHp,
  };
}
