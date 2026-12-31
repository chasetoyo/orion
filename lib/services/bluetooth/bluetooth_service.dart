import '../../core/result/result.dart';
import '../../core/units/position_fix.dart';
import '../api/models/api_device.dart';
import '../obd/obd_channel.dart';
import '../obd/obd_snapshot.dart';
import 'device_battery.dart';
import 'device_gps_signal.dart';
import 'device_information.dart';
import 'device_link.dart';
import 'discovered_device.dart';

/// Whether we may use the Bluetooth radio, and if not, why.
///
/// Shaped like [LocationAvailability] deliberately: the distinctions drive
/// different UI, and a screen that has already learned one of these enums can
/// read the other. [denied] is worth asking about again, [deniedForever] needs
/// a trip to system settings, and [adapterOff] is the radio being switched off
/// entirely, which no per-app permission screen can fix.
enum BluetoothAvailability {
  ready,
  denied,
  deniedForever,
  adapterOff,
  unsupported;

  bool get isReady => this == BluetoothAvailability.ready;

  /// True when prompting again could plausibly change the answer.
  bool get isRequestable => this == BluetoothAvailability.denied;
}

/// The app's entire dependency on Bluetooth.
///
/// Same rule as auth, http, media and location: Spring's packages —
/// `ble_core`, `elm327_obd_bluetooth` — are importable only under
/// `services/bluetooth/spring/`. Tests override this with a fake and never
/// touch a platform channel.
abstract interface class BluetoothService {
  /// The current radio and permission state, without prompting.
  Future<BluetoothAvailability> availability();

  /// Prompts for whatever the platform requires, and reports the result.
  Future<BluetoothAvailability> request();

  /// Sends the driver to this app's entry in system settings.
  ///
  /// The only way out of [BluetoothAvailability.deniedForever], and also
  /// where a driver must go to forget a bonded device on iOS.
  Future<void> openAppSettings();

  /// Devices of [type] within range, streamed as they are discovered.
  ///
  /// Filtered by that device family's GATT profile, so the picker shows
  /// candidates rather than every BLE device in the paddock. Ends when the
  /// scan window closes; cancel the subscription to stop early.
  ///
  /// An OBD-II adapter has no name of its own to filter on, only the many it is
  /// sold under. [showAll] drops that filter for one called something else;
  /// [verify] is what keeps the wrong device out.
  Stream<DiscoveredDevice> scan(ApiDeviceType type, {bool showAll = false});

  /// Opens a link to [device], confirms it really is what it advertised, and
  /// resolves the identifier the account will record it under.
  ///
  /// This is what makes pairing fail-safe: nothing is registered with Perseus
  /// until a device has actually answered. The link is left **open** on
  /// success so the caller can register it and hand it to the link registry
  /// without a second connect; call [disconnect] if registration then fails.
  Future<Result<VerifiedDevice>> verify(DiscoveredDevice device);

  /// Opens a link to an already-paired device and holds it open.
  ///
  /// The standby connection, and deliberately not a recording one: it proves
  /// the hardware is here and makes the card say so, without starting a
  /// session. [gpsFixes] and [obdReadings] **ride this link rather than
  /// replacing it** when a session begins, because two links to one
  /// peripheral is how a BLE stack ends up refusing both — and because a
  /// device that was connected before Start should still be connected after
  /// it.
  ///
  /// Matches [hardwareId] exactly the way the recording streams do, so a
  /// device standby claims to have reached is one a session can find.
  ///
  /// Fails with [BluetoothFailureReason.deviceNotFound] when the scan
  /// completes and nothing answered to that identifier, which is the answer
  /// that means the pairing may be stale rather than the device merely off.
  Future<Result<void>> connect(String hardwareId, ApiDeviceType type);

  /// Live position fixes from the GPS device recorded under [hardwareId].
  ///
  /// Scans for the device, connects, and emits only readings the receiver
  /// vouches for — a 3D fix with its OK bit set and coordinates it has not
  /// flagged invalid. Readings that fail that test are dropped rather than
  /// recorded, because a position the device disowns is worse than a gap.
  ///
  /// **Ends when the link drops.** It does not reconnect and does not fall
  /// back to the phone: a session that silently switched from a logger's data to
  /// 1 Hz phone data halfway through would produce one file with
  /// two incompatible halves and nothing to say which was which.
  ///
  /// Errors with a [BluetoothFailure] if no matching device can be found.
  Stream<PositionFix> gpsFixes(String hardwareId, ApiDeviceType type);

  /// The engine channels the OBD layer already knows how to decode.
  ///
  /// Lives here rather than as an Orion constant so the scale and offset for
  /// every standard PID are written down once. Duplicating the catalogue on
  /// this side of the boundary would create two places for "coolant is minus
  /// forty" to be right, and eventually one place for it to be wrong.
  List<ObdChannel> get standardObdChannels;

  /// Manufacturer-specific channels, one group per car platform.
  ///
  /// Kept out of [standardObdChannels] because everything in that list is on
  /// by default, and a car should not be polled for another car's PIDs.
  List<ObdChannelGroup> get vehicleObdChannels;

  /// Engine readings from the OBD-II adapter recorded under [hardwareId].
  ///
  /// Every snapshot carries the latest value of every channel that has
  /// answered so far, because a sample needs the whole picture rather than
  /// whichever PID replied most recently.
  ///
  /// **Ends when the link drops, or when the vehicle has refused every
  /// channel.** It does not reconnect. The caller is expected to carry on
  /// without it: this is engine data riding along with a lap timer, and a
  /// missing adapter must never be what stops a session.
  ///
  /// **Ending it does not disconnect the adapter**, or undo its setup. The next
  /// caller starts reading at once, and callers that overlap take turns.
  ///
  /// Errors with a [BluetoothFailure] if the adapter cannot be found.
  Stream<ObdSnapshot> obdReadings(String hardwareId, List<ObdChannel> channels);

  /// Drops the link to [hardwareId], if this app holds one.
  Future<void> disconnect(String hardwareId);

  /// Disconnects and clears the OS-level bond where the platform allows it.
  ///
  /// Returns whether the bond was actually removed. **False on iOS always** —
  /// Core Bluetooth exposes no API for it, so only the user can, from system
  /// settings. Callers use the answer to decide whether to say so rather than
  /// claiming to have done something they did not.
  Future<bool> forget(String hardwareId);

  /// Live link state for every device this app is currently connected to,
  /// keyed by hardware identifier.
  ///
  /// Reports only links *this app holds*. It is deliberately not a
  /// reachability claim: a passive scan could say "in range", but that is a
  /// weaker fact that would read as a lie the moment a driver tapped a card
  /// and the connection failed.
  Stream<Map<String, DeviceLinkState>> linkStates();

  /// The most recent link states, for a synchronous first build.
  Map<String, DeviceLinkState> get currentLinkStates;

  /// Whether the car behind each linked OBD adapter is answering, keyed by
  /// hardware identifier. No entry means it has not been asked yet: a link to
  /// the adapter says nothing about the car.
  Stream<Map<String, bool>> carAnswers();

  Map<String, bool> get currentCarAnswers;

  /// Asks the car once. Does nothing without a link, or while a poll is
  /// already asking.
  Future<void> checkCar(String hardwareId);

  /// Battery level for every connected device that reports one, keyed by
  /// hardware identifier.
  ///
  /// Only ever populated for a device this app is *linked to*: charge is not
  /// advertised, it arrives inside the telemetry the device pushes once
  /// connected. So a device that has never answered has no entry, and one that
  /// drops keeps its last reading rather than reverting to nothing — a level
  /// from five minutes ago is still the right thing to tell a driver deciding
  /// whether to find a cable.
  ///
  /// An ELM327 adapter never appears here at all. It runs off the OBD port, so
  /// there is no charge to report and a "100%" would be an invention.
  Stream<Map<String, DeviceBattery>> batteryLevels();

  /// The most recent battery levels, for a synchronous first build.
  Map<String, DeviceBattery> get currentBatteryLevels;

  /// The receiver's GPS signal, for every connected device that reports one,
  /// keyed by hardware identifier.
  ///
  /// Same absence convention as [batteryLevels]: arrives inside the telemetry
  /// once linked, so a device that has never answered has no entry, and one
  /// that drops keeps its last reading.
  Stream<Map<String, DeviceGpsSignal>> gpsSignals();

  /// The most recent GPS signal readings, for a synchronous first build.
  Map<String, DeviceGpsSignal> get currentGpsSignals;

  /// What each device published about itself, keyed by hardware identifier.
  ///
  /// **Not a reading, unlike [batteryLevels] and [gpsSignals].** These are read
  /// once off the standby link and are facts about the hardware rather than
  /// about this moment, so an entry survives a disconnect intact rather than
  /// reverting to a placeholder. A firmware revision does not stop being true
  /// because the device is out of range.
  ///
  /// Read once per link rather than polled, because none of it can change while
  /// the link is up: the only way a RaceBox's firmware revision changes is a
  /// flash, which drops the connection.
  ///
  /// Sparse, like the others. A device with no entry has not answered yet; a
  /// device with an entry whose fields are all null answered and had nothing to
  /// publish, which is a different thing and is why the entry exists at all.
  Stream<Map<String, DeviceInformation>> deviceInformation();

  /// The most recent device information, for a synchronous first build.
  Map<String, DeviceInformation> get currentDeviceInformation;

  /// Releases every link and any scan in progress.
  Future<void> dispose();
}
