import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/position_fix.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/bluetooth/device_battery.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/location/location_service.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/telemetry/paired_gps_device.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import 'gps_preview.dart';

/// How well one input to a session is covered.
///
/// The order is the order of a pre-flight check: every state below [ready] is
/// something still happening or something the driver has to deal with, and the
/// screen decides what to do from that alone.
enum ReadySlotState {
  /// Live. Fixes are arriving, or the adapter is answering.
  ready,

  /// A link is being opened.
  connecting,

  /// Linked, but nothing usable has come out of it yet — a receiver with no
  /// fix. The state that used to be discovered as "Waiting for GPS…" *after*
  /// the driver had committed to a session.
  acquiring,

  /// Stopped on something only the driver can clear: a radio switched off, a
  /// permission never granted, hardware that will not answer. Always carries a
  /// [ReadySlot.blocker] saying which.
  blocked,

  /// Nothing paired, and nothing required. The vehicle slot on a phone that
  /// has never seen an adapter — not a fault, and not worth a red tile.
  absent,
}

enum ReadySlotKind { gps, vehicle }

/// What has to change before a [ReadySlotState.blocked] slot can go green.
///
/// Each value maps to exactly one action the pre-flight card can offer, which
/// is the whole reason the distinctions exist — "Bluetooth is off" and
/// "Bluetooth was refused" read the same to a driver but need different
/// buttons.
enum ReadyBlocker {
  /// Location is granted for the foreground only, or not at all. Requestable.
  locationPermission,

  /// The driver has to open settings for it — refused for good.
  locationSettings,

  /// The device's location switch is off entirely.
  locationService,

  bluetoothOff,

  /// Refused, but asking again could still work.
  bluetoothPermission,

  /// Refused for good, or the platform has no radio to offer.
  bluetoothSettings,

  /// Radio fine, permission fine, hardware not answering.
  deviceUnreachable,
}

/// What the receiver is actually managing right now.
///
/// **Deliberately coarse.** A RaceBox emits at 25 Hz and every packet carries a
/// slightly different accuracy figure; holding the raw [PositionFix] here would
/// give the value no equality worth having and rebuild the timer screen twenty-
/// five times a second. Rounded to the metre, this changes a few times a minute
/// — and sub-metre precision on a GPS error estimate was never real anyway.
@immutable
class GpsQuality {
  const GpsQuality({this.accuracyM, this.satellites});

  /// Reads one off a fix, rounding as described above.
  factory GpsQuality.of(PositionFix fix) =>
      GpsQuality(accuracyM: fix.accuracyM?.round(), satellites: fix.satellites);

  /// Horizontal error radius, to the nearest metre. Larger is worse.
  final int? accuracyM;

  /// Null from the phone — see [PositionFix.satellites].
  final int? satellites;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GpsQuality &&
          other.accuracyM == accuracyM &&
          other.satellites == satellites;

  @override
  int get hashCode => Object.hash(accuracyM, satellites);
}

/// One input to a session, and how well it is covered right now.
@immutable
class ReadySlot {
  const ReadySlot({
    required this.kind,
    required this.state,
    this.type = ApiDeviceType.unknown,
    this.deviceName = '',
    this.hardwareId,
    this.usesPhone = false,
    this.blocker,
    this.battery,
    this.quality,
  });

  final ReadySlotKind kind;
  final ReadySlotState state;

  /// The paired hardware, and the name it advertises. [ApiDeviceType.unknown]
  /// with nothing paired.
  final ApiDeviceType type;
  final String deviceName;

  /// Null when nothing is paired for this slot.
  final String? hardwareId;

  /// Whether the phone's own receiver is covering this slot.
  ///
  /// Not the same as `hardwareId == null`: a driver with a device paired can
  /// still choose the handset.
  final bool usesPhone;

  /// Set exactly when [state] is [ReadySlotState.blocked].
  final ReadyBlocker? blocker;

  /// Charge, for hardware that reports it and has. Sparse by design — absence
  /// means "does not say", never "empty".
  final DeviceBattery? battery;

  /// How good the last fix was, for the GPS slot only.
  final GpsQuality? quality;

  bool get isPaired => hardwareId != null;

  bool get isReady => state == ReadySlotState.ready;

  /// Whether something is happening that will resolve itself if the driver
  /// waits. The one distinction the start button cares about, because it is
  /// the difference between "not yet" and "not going to".
  bool get isWorking =>
      state == ReadySlotState.connecting || state == ReadySlotState.acquiring;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReadySlot &&
          other.kind == kind &&
          other.state == state &&
          other.type == type &&
          other.deviceName == deviceName &&
          other.hardwareId == hardwareId &&
          other.usesPhone == usesPhone &&
          other.blocker == blocker &&
          other.battery == battery &&
          other.quality == quality;

  @override
  int get hashCode => Object.hash(
    kind,
    state,
    type,
    deviceName,
    hardwareId,
    usesPhone,
    blocker,
    battery,
    quality,
  );
}

/// Whether a session started right now would record everything it could.
@immutable
class SessionReadiness {
  const SessionReadiness({required this.gps, required this.vehicle});

  final ReadySlot gps;
  final ReadySlot vehicle;

  List<ReadySlot> get slots => <ReadySlot>[gps, vehicle];

  /// **The gate.** No position, no session.
  ///
  /// Engine data is not on this list and never will be: nothing on a phone
  /// measures manifold pressure, so refusing to time laps without an adapter
  /// would refuse to time laps for most drivers. A position is different —
  /// without one there is nothing to time, and a stopwatch that opens and then
  /// says "waiting for GPS" has simply moved the wait somewhere the driver can
  /// do less about it.
  bool get canStart => gps.isReady;

  /// True while the answer is still arriving, so the button can say "nearly"
  /// rather than "no".
  bool get isSettling => gps.isWorking;

  /// Whether the driver could go out on the handset instead.
  ///
  /// The escape hatch from a logger that is flat, asleep or in the other car.
  /// Without it a paired RaceBox that will not answer was a dead Start button
  /// and nothing else — the phone in the driver's hand has a receiver in it,
  /// and refusing to time laps on hardware they own less of is not a decision
  /// this app gets to make for them.
  ///
  /// [ReadySlot.usesPhone] is false exactly when a logger is supposed to be
  /// covering this slot, so this is "there is a logger, and it is not doing the
  /// job". Deliberately not narrowed to [ReadySlotState.blocked]: a logger that
  /// is out of range cycles between connecting and blocked every scan window,
  /// and a Start button that greyed itself out every twelve seconds would be
  /// worse than one that stays live and explains itself when tapped.
  bool get canFallBackToPhone => !gps.usesPhone && !gps.isReady;

  /// Hardware the driver owns that will not be recorded from.
  ///
  /// Only ever the vehicle adapter: GPS is gated by [canStart], and a slot with
  /// nothing paired is not a disappointment worth a sheet — it is a driver who
  /// does not own an adapter, being asked about it before every session.
  List<ReadySlot> get warnings => <ReadySlot>[
    if (vehicle.isPaired && !vehicle.isReady) vehicle,
  ];

  /// The one thing to explain on screen, GPS first — it is the slot that stops
  /// a session, and a radio that is off blocks both slots with one cause.
  ReadySlot? get blocked {
    if (gps.state == ReadySlotState.blocked) return gps;
    if (vehicle.state == ReadySlotState.blocked) return vehicle;
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionReadiness && other.gps == gps && other.vehicle == vehicle;

  @override
  int get hashCode => Object.hash(gps, vehicle);
}

/// The rules, as a pure function.
///
/// Split from the provider so the table in the spec can be tested directly,
/// without a container and without a stream that has to emit first.
SessionReadiness resolveReadiness({
  required PairedGpsDevice? gpsDevice,
  required String? obdId,
  required Map<String, DeviceLinkState> links,
  required Map<String, DeviceBattery> batteries,
  required LocationAvailability? location,
  required BluetoothAvailability? bluetooth,
  bool usePhoneGps = false,
  GpsQuality? quality,
}) {
  return SessionReadiness(
    gps: _gpsSlot(
      gpsDevice: gpsDevice,
      links: links,
      batteries: batteries,
      location: location,
      bluetooth: bluetooth,
      usePhoneGps: usePhoneGps,
      quality: quality,
    ),
    vehicle: _vehicleSlot(
      obdId: _normalise(obdId),
      links: links,
      batteries: batteries,
      bluetooth: bluetooth,
    ),
  );
}

/// An empty string in the mirror is a half-written preference, not a device.
String? _normalise(String? hardwareId) =>
    hardwareId == null || hardwareId.isEmpty ? null : hardwareId;

ReadySlot _gpsSlot({
  required PairedGpsDevice? gpsDevice,
  required Map<String, DeviceLinkState> links,
  required Map<String, DeviceBattery> batteries,
  required LocationAvailability? location,
  required BluetoothAvailability? bluetooth,
  required bool usePhoneGps,
  required GpsQuality? quality,
}) {
  // Which receiver this session would actually record from — the same question
  // `telemetrySourceProvider` answers, asked the same way round, so the tile
  // can never describe a source the recorder would not open.
  final bool phone = gpsDevice == null || usePhoneGps;

  ReadySlot slot(ReadySlotState state, {ReadyBlocker? blocker}) => ReadySlot(
    kind: ReadySlotKind.gps,
    state: state,
    type: gpsDevice?.type ?? ApiDeviceType.unknown,
    deviceName: gpsDevice?.name ?? '',
    hardwareId: gpsDevice?.hardwareId,
    usesPhone: phone,
    blocker: blocker,
    battery: phone ? null : batteries[gpsDevice.hardwareId],
    quality: quality,
  );

  if (phone) {
    // Null is "not answered yet", not "denied". The platform takes a frame or
    // two, and blocking on unknown painted every visit to the tab with a red
    // tile that corrected itself a moment later.
    if (location == null) return slot(ReadySlotState.connecting);

    final ReadyBlocker? denied = switch (location) {
      // While-in-use is enough: a session starts with the app in front, and
      // the background-location flags plus the Android foreground service keep
      // it recording once the screen locks. Demanding "Always" up front loses
      // drivers who would have said yes to the lesser ask.
      LocationAvailability.grantedAlways ||
      LocationAvailability.grantedWhileInUse => null,
      LocationAvailability.serviceDisabled => ReadyBlocker.locationService,
      LocationAvailability.deniedForever => ReadyBlocker.locationSettings,
      LocationAvailability.denied => ReadyBlocker.locationPermission,
    };
    if (denied != null) return slot(ReadySlotState.blocked, blocker: denied);

    return slot(
      quality == null ? ReadySlotState.acquiring : ReadySlotState.ready,
    );
  }

  // A GPS device needs a radio, not location permission — the position comes from
  // the logger's own receiver, which is why a driver with one on the dash is
  // never asked about location at all.
  final ReadyBlocker? radio = _radioBlocker(bluetooth);
  if (radio != null) return slot(ReadySlotState.blocked, blocker: radio);

  return switch (links[gpsDevice.hardwareId] ?? DeviceLinkState.disconnected) {
    DeviceLinkState.connecting => slot(ReadySlotState.connecting),
    DeviceLinkState.connected => slot(
      quality == null ? ReadySlotState.acquiring : ReadySlotState.ready,
    ),
    DeviceLinkState.disconnected => slot(
      ReadySlotState.blocked,
      blocker: ReadyBlocker.deviceUnreachable,
    ),
  };
}

ReadySlot _vehicleSlot({
  required String? obdId,
  required Map<String, DeviceLinkState> links,
  required Map<String, DeviceBattery> batteries,
  required BluetoothAvailability? bluetooth,
}) {
  // No phone fallback here, and there never will be. A missing adapter does not
  // mean coarser engine data, it means none.
  if (obdId == null) {
    return const ReadySlot(
      kind: ReadySlotKind.vehicle,
      state: ReadySlotState.absent,
    );
  }

  ReadySlot slot(ReadySlotState state, {ReadyBlocker? blocker}) => ReadySlot(
    kind: ReadySlotKind.vehicle,
    state: state,
    type: ApiDeviceType.veepeak,
    hardwareId: obdId,
    blocker: blocker,
    battery: batteries[obdId],
  );

  final ReadyBlocker? radio = _radioBlocker(bluetooth);
  if (radio != null) return slot(ReadySlotState.blocked, blocker: radio);

  return switch (links[obdId] ?? DeviceLinkState.disconnected) {
    DeviceLinkState.connected => slot(ReadySlotState.ready),
    DeviceLinkState.connecting => slot(ReadySlotState.connecting),
    DeviceLinkState.disconnected => slot(
      ReadySlotState.blocked,
      blocker: ReadyBlocker.deviceUnreachable,
    ),
  };
}

/// Unresolved availability is optimistic for the same reason location is: the
/// answer is one platform call away and a tile that flashes red first is worse
/// than one that waits a frame.
ReadyBlocker? _radioBlocker(BluetoothAvailability? bluetooth) =>
    switch (bluetooth) {
      null || BluetoothAvailability.ready => null,
      BluetoothAvailability.adapterOff => ReadyBlocker.bluetoothOff,
      BluetoothAvailability.denied => ReadyBlocker.bluetoothPermission,
      BluetoothAvailability.deniedForever ||
      BluetoothAvailability.unsupported => ReadyBlocker.bluetoothSettings,
    };

/// What the timer screen watches.
///
/// Pairing is read from the [KeyValueStore] mirror rather than the devices
/// endpoint, for the same reason [telemetrySourceProvider] does: a session
/// starts at a circuit, and a circuit is where there is no signal. Asking the
/// network which devices are paired would show "Not paired" to a driver with a
/// RaceBox on the dash.
///
/// The link and battery streams are read best-effort. Neither has emitted on
/// the first frame, and a tile that waited for them would show nothing at the
/// one moment the driver is looking at it.
final Provider<SessionReadiness> sessionReadinessProvider =
    Provider<SessionReadiness>(
      (Ref ref) => _readiness(
        ref,
        source: ref.watch(gpsSourcePreferenceProvider),
        fix: ref.watch(gpsPreviewProvider),
      ),
      name: 'sessionReadiness',
    );

/// The GPS slot as it would be on one receiver, whether or not it is the one in
/// use.
final AutoDisposeProviderFamily<ReadySlot, GpsSourcePreference>
gpsSlotOfProvider = Provider.autoDispose.family<ReadySlot, GpsSourcePreference>(
  (Ref ref, GpsSourcePreference source) {
    // The one in use already has a feed; opening a second would only ask the
    // same receiver twice.
    if (source == ref.watch(gpsSourceInUseProvider)) {
      return ref.watch(sessionReadinessProvider).gps;
    }
    return _readiness(
      ref,
      source: source,
      fix: ref.watch(gpsPreviewOfProvider(source)),
    ).gps;
  },
  name: 'gpsSlotOf',
);

SessionReadiness _readiness(
  Ref ref, {
  required GpsSourcePreference source,
  required AsyncValue<PositionFix> fix,
}) {
  // Through the providers, never `store.getString` directly. The store is
  // mutated in place, so a bare read is never told that a device has just been
  // paired — which is exactly how a fresh RaceBox stayed invisible here until
  // the app was restarted.
  return resolveReadiness(
    gpsDevice: ref.watch(pairedGpsDeviceProvider),
    obdId: ref.watch(pairedObdAdapterProvider),
    links:
        ref.watch(deviceLinkStatesProvider).valueOrNull ??
        const <String, DeviceLinkState>{},
    batteries:
        ref.watch(deviceBatteryProvider).valueOrNull ??
        const <String, DeviceBattery>{},
    location: ref.watch(locationAvailabilityProvider).valueOrNull,
    bluetooth: ref.watch(bluetoothAvailabilityProvider).valueOrNull,
    usePhoneGps: source == GpsSourcePreference.phone,
    quality: fix.whenOrNull(data: GpsQuality.of),
  );
}
