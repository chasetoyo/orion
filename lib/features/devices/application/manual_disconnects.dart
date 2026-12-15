import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hardware the driver has told us to leave alone.
///
/// **Disconnecting is an instruction, not an observation**, and until this
/// existed the app read it as the latter. Two things open a link to whatever is
/// paired the moment they notice one is missing — [DeviceConnectionController]'s
/// sweep and the lap timer's GPS preview, which scans and connects on its own
/// when there is no standby link to ride — so a tap on Disconnect was undone
/// within the second by whichever of them saw the link go first. The device
/// dropped and came straight back, and there was no way to say otherwise.
///
/// **Deliberately not persisted**, and for the same reason
/// `phoneGpsOverrideProvider` is not: the reasons a driver disconnects — moving
/// the logger to another car, saving its charge between sessions, quieting one
/// that is misbehaving — last the afternoon, and a relaunch is a clear enough
/// statement of fresh intent.
///
/// Cleared by anything that is the driver asking for the opposite: tapping
/// Connect, or unpairing the device outright.
class ManualDisconnects extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void hold(String hardwareId) {
    if (state.contains(hardwareId)) return;
    state = <String>{...state, hardwareId};
  }

  void release(String hardwareId) {
    if (!state.contains(hardwareId)) return;
    state = <String>{...state}..remove(hardwareId);
  }
}

final NotifierProvider<ManualDisconnects, Set<String>>
manualDisconnectsProvider = NotifierProvider<ManualDisconnects, Set<String>>(
  ManualDisconnects.new,
  name: 'manualDisconnects',
);
