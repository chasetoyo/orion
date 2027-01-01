import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/bluetooth/device_battery.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_status_dot.dart';
import '../../../devices/presentation/device_label.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/session_readiness.dart';

/// One input to the session, as a card: its icon, its name, and whether it is
/// ready.
///
/// Tinted from the link colours rather than the delta ones. Green-for-faster
/// and red-for-slower belong to lap timing and mean something precise there;
/// borrowing them for "connected" would put four different greens on a
/// driver's screen in one session. The GPS and OBD-II screens paint connection
/// state in the same colours, so one fact reads the same in both places.
class ReadyTile extends ConsumerWidget {
  const ReadyTile({
    required this.slot,
    required this.onTap,
    this.overMap = false,
    super.key,
  });

  final ReadySlot slot;
  final VoidCallback onTap;

  /// Whether a map is behind it, which a see-through card would tangle with.
  final bool overMap;

  /// Fixed for a given text size, so the map can keep its credits above it.
  static double heightOf(BuildContext context) =>
      AppSpacing.xxxl + MediaQuery.textScalerOf(context).scale(44);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final Color tone = readySlotTone(palette, slot);

    final String kind = switch (slot.kind) {
      ReadySlotKind.gps => strings.timerReadyGps,
      ReadySlotKind.vehicle => strings.obdTitle,
    };
    final String name = switch (slot.kind) {
      ReadySlotKind.gps => readySlotTitle(strings, slot),
      ReadySlotKind.vehicle => strings.obdTitle,
    };
    final String detail = <String?>[
      readySlotChargeLine(strings, slot),
      readySlotStatusLine(strings, slot),
      gpsQualityLine(strings, ref.watch(unitsProvider), slot),
    ].whereType<String>().join(' · ');
    final String status = detail.isEmpty ? strings.timerReadyConnected : detail;

    return RlPressable(
      onPressed: onTap,
      scale: 0.98,
      semanticLabel: '$kind, $name, $status',
      child: Container(
        height: heightOf(context),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: overMap ? palette.surfaceRaised : palette.quietFill,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Icon(
                  readySlotIcon(slot.kind),
                  size: 22,
                  color: slot.state == ReadySlotState.absent
                      ? palette.inkMuted
                      : palette.ink,
                ),
                _StateMark(slot: slot, tone: tone),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.bodyMedium?.copyWith(
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                // Shrunk rather than cut: a half-read "Turn on Blue…" is the
                // one line here that has to be understood.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    status,
                    maxLines: 1,
                    style: context.typography.bodySmall?.copyWith(
                      height: 1.35,
                      color: switch (slot.state) {
                        ReadySlotState.ready ||
                        ReadySlotState.resting => palette.inkMuted,
                        ReadySlotState.absent => palette.accent,
                        ReadySlotState.connecting ||
                        ReadySlotState.acquiring ||
                        ReadySlotState.blocked => palette.linkPendingInk,
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Which of four things a device needs from the driver: nothing, a moment, a
/// tap, or pairing. Told apart by shape as well as colour.
class _StateMark extends StatelessWidget {
  const _StateMark({required this.slot, required this.tone});

  final ReadySlot slot;
  final Color tone;

  static const double _size = 20;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    // A phone standing in for a receiver works, and is still an offer to pair.
    final bool canPair =
        slot.state == ReadySlotState.absent ||
        (slot.isReady && slot.usesPhone && !slot.isPaired);

    return SizedBox.square(
      dimension: _size,
      child: canPair
          ? Icon(Icons.add_rounded, size: _size, color: palette.accent)
          : switch (slot.state) {
              ReadySlotState.ready ||
              ReadySlotState.resting ||
              ReadySlotState.absent => Center(
                child: RlStatusDot(color: tone, size: 10),
              ),
              ReadySlotState.connecting || ReadySlotState.acquiring => Padding(
                padding: const EdgeInsets.all(AppSpacing.xxs),
                child: _WaitRing(color: tone, track: palette.quietFill),
              ),
              ReadySlotState.blocked => Center(
                child: RlGlyph(RlGlyphs.chevronRight, size: 16, color: tone),
              ),
            },
    );
  }
}

/// A turning part of a ring. Held still where the phone asks for less motion.
class _WaitRing extends StatelessWidget {
  const _WaitRing({required this.color, required this.track});

  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) => CircularProgressIndicator(
    value: MediaQuery.disableAnimationsOf(context) ? 0.25 : null,
    strokeWidth: 2.5,
    color: color,
    backgroundColor: track,
  );
}

/// The mark for each input, the same one its own settings screen uses.
IconData readySlotIcon(ReadySlotKind kind) => switch (kind) {
  ReadySlotKind.gps => Icons.satellite_alt_rounded,
  ReadySlotKind.vehicle => Icons.directions_car_rounded,
};

/// The one colour a slot's state is worth.
///
/// [ReadySlotState.absent] is deliberately not red. A driver who has never
/// owned an OBD adapter is not looking at a fault, and a checklist that shows
/// one every single session teaches drivers to ignore the checklist.
Color readySlotTone(AppPalette palette, ReadySlot slot) => switch (slot.state) {
  ReadySlotState.ready => palette.linkUp,
  // Blocked shares the amber: both mean "not yet". Grey made hardware the
  // driver owns look as optional as hardware they do not.
  ReadySlotState.connecting ||
  ReadySlotState.acquiring ||
  ReadySlotState.blocked => palette.linkPending,
  ReadySlotState.resting || ReadySlotState.absent => palette.inkFaint,
};

/// What covers this slot — the hardware's name, or the handset standing in.
String readySlotTitle(AppStrings strings, ReadySlot slot) {
  if (slot.usesPhone) return strings.timerReadyPhoneGps;
  if (!slot.isPaired) return strings.timerReadyNotPaired;
  return deviceLabel(strings, slot.type, slot.deviceName);
}

/// What to do about this slot, or what it is waiting on. Null when it is
/// ready.
///
/// The dot alone was not enough: drivers started sessions without noticing
/// that an input was not there. Where it names a tap, the timer screen's tile
/// does exactly that.
String? readySlotStatusLine(AppStrings strings, ReadySlot slot) =>
    switch (slot.state) {
      ReadySlotState.ready => null,
      ReadySlotState.connecting => strings.timerReadyConnecting,
      ReadySlotState.acquiring => switch (slot.kind) {
        ReadySlotKind.gps => strings.timerReadyNoFix,
        ReadySlotKind.vehicle => strings.timerReadyNoCarData,
      },
      ReadySlotState.resting => strings.timerReadyConnectsOnStart,
      ReadySlotState.absent => strings.timerReadyTapToPair,
      ReadySlotState.blocked => switch (slot.blocker) {
        ReadyBlocker.bluetoothOff => strings.timerReadyBluetoothOff,
        ReadyBlocker.locationService => strings.timerReadyLocationOff,
        ReadyBlocker.locationPermission ||
        ReadyBlocker.locationSettings ||
        ReadyBlocker.bluetoothPermission ||
        ReadyBlocker.bluetoothSettings => strings.timerReadyNoPermission,
        ReadyBlocker.deviceUnreachable ||
        null => strings.timerReadyTapToConnect,
      },
    };

/// Charge, for hardware that reports it and is connected. It needs no fix: a
/// receiver sends it from its first packet.
String? readySlotChargeLine(AppStrings strings, ReadySlot slot) {
  final bool isLinked = slot.isReady || slot.state == ReadySlotState.acquiring;
  if (!isLinked || slot.usesPhone) return null;
  final DeviceBattery? battery = slot.battery;
  if (battery == null) return null;
  return strings.timerReadyCharge(battery.percent);
}

/// What the receiver is managing: error radius, and satellites where they are
/// reported.
///
/// Only ever shown for a slot that is [ReadySlotState.ready] — the states below
/// it say what they are waiting on in words, and a stale accuracy figure under
/// "Acquiring…" would describe a fix that is no longer arriving.
String? gpsQualityLine(AppStrings strings, UnitSystem units, ReadySlot slot) {
  if (slot.kind != ReadySlotKind.gps || !slot.isReady) return null;

  final GpsQuality? quality = slot.quality;
  if (quality == null) return null;

  final int? accuracyM = quality.accuracyM;
  final int? satellites = quality.satellites;

  return <String>[
    if (accuracyM != null)
      units == UnitSystem.metric
          ? strings.timerReadyAccuracyMetres(accuracyM)
          : strings.timerReadyAccuracyFeet(
              Distance.fromMetres(accuracyM.toDouble()).feet.round(),
            ),
    if (satellites != null) strings.timerReadySatellites(satellites),
  ].join(' · ');
}
