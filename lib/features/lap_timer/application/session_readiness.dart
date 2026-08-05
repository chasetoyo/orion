import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/position_fix.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_battery.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import 'gps_preview.dart';

/// How well one input to a session is covered.
enum ReadySlotState {
  /// Hardware is paired and answering.
  ready,

  /// Paired, and the radio is mid-handshake.
  connecting,

  /// Something will be recorded, and it will be worse.
  ///
  /// The case that earns this enum its fourth value. A phone with no RaceBox
  /// is not broken — it will time laps — but a driver who could do better
  /// should be told, and calling that either "ready" or "missing" is a lie in
  /// one direction or the other.
  degraded,

  /// Nothing usable. Either no hardware is paired for a slot with no
  /// fallback, or paired hardware is not answering.
  missing,
}

enum ReadySlotKind { gps, vehicle }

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
    required this.type,
    this.hardwareId,
    this.battery,
    this.quality,
  });

  final ReadySlotKind kind;
  final ReadySlotState state;

  /// The hardware this slot would pair, which is what a tap on it opens.
  final ApiDeviceType type;

  /// Null when nothing is paired for this slot.
  final String? hardwareId;

  /// Charge, for hardware that reports it and has. Sparse by design — absence
  /// means "does not say", never "empty".
  final DeviceBattery? battery;

  /// How good the last fix was, for the GPS slot only.
  ///
  /// Null means no fix yet — which is exactly the state that used to be
  /// discovered as "Waiting for GPS…" on the stopwatch, after the driver had
  /// already committed to a session. It belongs here, before the green flag.
  final GpsQuality? quality;

  bool get isPaired => hardwareId != null;

  bool get isReady => state == ReadySlotState.ready;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReadySlot &&
          other.kind == kind &&
          other.state == state &&
          other.type == type &&
          other.hardwareId == hardwareId &&
          other.battery == battery &&
          other.quality == quality;

  @override
  int get hashCode =>
      Object.hash(kind, state, type, hardwareId, battery, quality);
}

/// Whether a session started right now would record everything it could.
@immutable
class SessionReadiness {
  const SessionReadiness({required this.gps, required this.vehicle});

  final ReadySlot gps;
  final ReadySlot vehicle;

  List<ReadySlot> get slots => <ReadySlot>[gps, vehicle];

  /// The slots to warn about, GPS first. Ordered, not a set: the warning sheet
  /// reads them out in this order and position is what makes it legible.
  List<ReadySlot> get notReady => <ReadySlot>[
    for (final ReadySlot slot in slots)
      if (!slot.isReady) slot,
  ];

  bool get isFullyReady => notReady.isEmpty;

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
  required String? raceBoxId,
  required String? obdId,
  required Map<String, DeviceLinkState> links,
  required Map<String, DeviceBattery> batteries,
  required bool? hasLocationAccess,
  GpsQuality? quality,
}) {
  return SessionReadiness(
    gps: _gpsSlot(
      raceBoxId: _normalise(raceBoxId),
      links: links,
      batteries: batteries,
      hasLocationAccess: hasLocationAccess,
      quality: quality,
    ),
    vehicle: _vehicleSlot(
      obdId: _normalise(obdId),
      links: links,
      batteries: batteries,
    ),
  );
}

/// An empty string in the mirror is a half-written preference, not a device.
String? _normalise(String? hardwareId) =>
    hardwareId == null || hardwareId.isEmpty ? null : hardwareId;

ReadySlot _gpsSlot({
  required String? raceBoxId,
  required Map<String, DeviceLinkState> links,
  required Map<String, DeviceBattery> batteries,
  required bool? hasLocationAccess,
  required GpsQuality? quality,
}) {
  // Outranks the hardware question entirely. Without a position there is no
  // timing at all, and a green tile over a permission the app does not have
  // would be the most expensive lie on the screen.
  //
  // Null is "not answered yet", not "denied". The platform takes a frame or
  // two, and blocking on unknown painted every visit to the tab with a red
  // "Location off" that corrected itself a moment later. Nothing is risked by
  // waiting: the start button gates on the resolved permission separately, so
  // an optimistic tile cannot start a session that a denial would refuse.
  if (hasLocationAccess == false) {
    return ReadySlot(
      kind: ReadySlotKind.gps,
      state: ReadySlotState.missing,
      type: ApiDeviceType.raceBoxMini,
      hardwareId: raceBoxId,
    );
  }

  if (raceBoxId == null) {
    // The phone can do this. Worse, but it can.
    return ReadySlot(
      kind: ReadySlotKind.gps,
      state: ReadySlotState.degraded,
      type: ApiDeviceType.raceBoxMini,
      quality: quality,
    );
  }

  return ReadySlot(
    kind: ReadySlotKind.gps,
    state: _fromLink(links[raceBoxId]),
    type: ApiDeviceType.raceBoxMini,
    hardwareId: raceBoxId,
    battery: batteries[raceBoxId],
    quality: quality,
  );
}

ReadySlot _vehicleSlot({
  required String? obdId,
  required Map<String, DeviceLinkState> links,
  required Map<String, DeviceBattery> batteries,
}) {
  // No `degraded` tier here, and there never will be. A missing adapter does
  // not mean coarser engine data, it means none — nothing on a phone measures
  // manifold pressure.
  if (obdId == null) {
    return const ReadySlot(
      kind: ReadySlotKind.vehicle,
      state: ReadySlotState.missing,
      type: ApiDeviceType.veepeak,
    );
  }

  return ReadySlot(
    kind: ReadySlotKind.vehicle,
    state: _fromLink(links[obdId]),
    type: ApiDeviceType.veepeak,
    hardwareId: obdId,
    battery: batteries[obdId],
  );
}

/// A device with no entry in the link map has never been reached this run,
/// which is [DeviceLinkState.disconnected] — the honest answer to "can I talk
/// to it right now".
ReadySlotState _fromLink(DeviceLinkState? link) =>
    switch (link ?? DeviceLinkState.disconnected) {
      DeviceLinkState.connected => ReadySlotState.ready,
      DeviceLinkState.connecting => ReadySlotState.connecting,
      DeviceLinkState.disconnected => ReadySlotState.missing,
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
    Provider<SessionReadiness>((Ref ref) {
      // Through the providers, never `store.getString` directly. The store is
      // mutated in place, so a bare read is never told that a device has just
      // been paired — which is exactly how a fresh RaceBox stayed invisible
      // here until the app was restarted.
      return resolveReadiness(
        raceBoxId: ref.watch(pairedRaceBoxProvider),
        obdId: ref.watch(pairedObdAdapterProvider),
        links:
            ref.watch(deviceLinkStatesProvider).valueOrNull ??
            const <String, DeviceLinkState>{},
        batteries:
            ref.watch(deviceBatteryProvider).valueOrNull ??
            const <String, DeviceBattery>{},
        // Unresolved reads as no access: the tile says "Location off" for the
        // frame or two before the platform answers, which is the safe way
        // round — a green tile that turns red is worse than the reverse.
        hasLocationAccess: ref
            .watch(locationAvailabilityProvider)
            .valueOrNull
            ?.allowsBackground,
        quality: ref.watch(gpsPreviewProvider).whenOrNull(data: GpsQuality.of),
      );
    }, name: 'sessionReadiness');
