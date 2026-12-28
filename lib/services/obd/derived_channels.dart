/// Channels worked out from what the car reports, recorded beside them.
const String enginePowerChannel = 'Engine Power (hp)';
const String boostChannel = 'Boost (psi)';

const String _torqueChannel = 'Engine Torque (%)';

/// Newton metres times revolutions per minute, per mechanical horsepower.
const double _nmRpmPerHp = 7120.9;

/// Horsepower at the crank per gram of air a second.
///
/// The usual rule of thumb for a petrol engine at full load, whatever its
/// size. A diesel breathes far more air than it burns, so this overstates one.
const double _hpPerGramOfAir = 1.25;

const double _psiPerKpa = 0.145038;

/// [values] with boost and engine power added, where the car reports enough
/// to work them out. Neither needs to know which car it is.
///
/// Power comes from the engine computer's own torque figure when there is one
/// and from the air the engine takes in otherwise. [torqueExpected] holds the
/// second back while the first may still arrive, so one session does not
/// start on one estimate and carry on with the other.
Map<String, double> withDerivedChannels(
  Map<String, double> values, {
  bool torqueExpected = false,
}) {
  final double? manifold = values['Manifold Pressure (kPa)'];
  final double? outside = values['Barometric Pressure (kPa)'];
  final double? power = _powerFromTorque(values);
  final double? air = values['MAF (g/s)'];

  return <String, double>{
    if (manifold != null && outside != null)
      boostChannel: (manifold - outside) * _psiPerKpa,
    if (power != null)
      enginePowerChannel: power
    else if (air != null && !torqueExpected)
      enginePowerChannel: air * _hpPerGramOfAir,
    // Last, so a channel the driver added under one of these names wins.
    ...values,
  };
}

/// Whether the session polls for torque and the car has not refused it.
bool expectsTorque(Iterable<String> polled, Iterable<String> givenUp) =>
    polled.contains(_torqueChannel) && !givenUp.contains(_torqueChannel);

double? _powerFromTorque(Map<String, double> values) {
  final double? rpm = values['Engine RPM'];
  final double? torque = values[_torqueChannel];
  final double? reference = values['Reference Torque (Nm)'];
  if (rpm == null || torque == null || reference == null) return null;
  return rpm * reference * torque / 100 / _nmRpmPerHp;
}
