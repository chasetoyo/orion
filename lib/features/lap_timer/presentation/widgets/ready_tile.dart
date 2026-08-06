import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/bluetooth/device_battery.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../devices/presentation/widgets/device_card.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/session_readiness.dart';

/// One line of the pre-flight check: what covers this input, and how well.
///
/// Tinted from the link colours rather than the delta ones. Green-for-faster
/// and red-for-slower belong to lap timing and mean something precise there;
/// borrowing them for "connected" would put four different greens on a
/// driver's screen in one session. `DeviceLinkPill` already paints connection
/// state in these colours on the devices screen, so one fact reads the same
/// in both places.
class ReadyTile extends StatefulWidget {
  const ReadyTile({required this.slot, required this.onTap, super.key});

  final ReadySlot slot;
  final VoidCallback onTap;

  @override
  State<ReadyTile> createState() => _ReadyTileState();
}

class _ReadyTileState extends State<ReadyTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    // Matches DeviceLinkPill: slow enough to read as breathing rather than
    // blinking, because waiting for Bluetooth is not an alarm.
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _syncPulse();
  }

  @override
  void didUpdateWidget(ReadyTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// Only ever running while something is still happening. A settled tile that
  /// keeps a ticker alive is a flat battery on a phone left in a cradle — and a
  /// `pumpAndSettle` that never returns.
  ///
  /// No `MediaQuery` read here: that requires an inherited-widget lookup,
  /// which cannot run from `initState` before the element has a place in the
  /// tree. Whether to actually animate is decided in `build` instead, same as
  /// `DeviceLinkPill`.
  void _syncPulse() {
    if (widget.slot.isWorking && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.slot.isWorking && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color tone = readySlotTone(context.palette, widget.slot);
    final Widget body = _Body(slot: widget.slot, tone: tone);

    final bool animate =
        widget.slot.isWorking && !MediaQuery.disableAnimationsOf(context);

    return RlPressable(
      onPressed: widget.onTap,
      scale: 0.98,
      highlight: tone.withValues(alpha: 0.08),
      child: animate
          ? FadeTransition(
              opacity: _pulse.drive(Tween<double>(begin: 1, end: 0.55)),
              child: body,
            )
          : body,
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.slot, required this.tone});

  final ReadySlot slot;
  final Color tone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String? quality = gpsQualityLine(
      strings,
      ref.watch(unitsProvider),
      slot,
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
        border: Border.all(color: tone.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(_icon(slot), size: 20, color: tone),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  switch (slot.kind) {
                    ReadySlotKind.gps => strings.timerReadyGps,
                    ReadySlotKind.vehicle => strings.timerReadyVehicle,
                  },
                  style: context.typography.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (slot.isReady)
                Icon(Icons.check_circle_rounded, size: 16, color: tone),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            readySlotTitle(strings, slot),
            style: context.typography.bodySmall?.copyWith(color: tone),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            readySlotDetail(strings, slot),
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkFaint,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (quality != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              quality,
              style: context.typography.labelSmall?.copyWith(
                color: palette.inkFaint,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  static IconData _icon(ReadySlot slot) => switch (slot.kind) {
    ReadySlotKind.gps => Icons.satellite_alt_rounded,
    ReadySlotKind.vehicle => Icons.directions_car_rounded,
  };
}

/// The one colour a slot's state is worth.
///
/// [ReadySlotState.absent] is deliberately not red. A driver who has never
/// owned an OBD adapter is not looking at a fault, and a checklist that shows
/// one every single session teaches drivers to ignore the checklist.
Color readySlotTone(AppPalette palette, ReadySlot slot) => switch (slot.state) {
  ReadySlotState.ready => palette.linkUp,
  ReadySlotState.connecting || ReadySlotState.acquiring => palette.linkPending,
  ReadySlotState.blocked => palette.linkDown,
  ReadySlotState.absent => palette.inkFaint,
};

/// What covers this slot — the hardware's name, or the handset standing in.
String readySlotTitle(AppStrings strings, ReadySlot slot) {
  if (slot.usesPhone) return strings.timerReadyPhoneGps;
  if (!slot.isPaired) return strings.timerReadyNotPaired;
  return DeviceCard.typeLabel(strings, slot.type);
}

/// The second line: what it is doing, or what is stopping it.
String readySlotDetail(AppStrings strings, ReadySlot slot) {
  return switch (slot.state) {
    ReadySlotState.ready when slot.usesPhone => strings.timerReadyReceiving,
    ReadySlotState.ready => _batteryOr(
      strings,
      slot,
      strings.devicesStatusConnected,
    ),
    ReadySlotState.connecting => strings.devicesStatusConnecting,
    ReadySlotState.acquiring => strings.timerReadyAcquiring,
    ReadySlotState.absent => strings.timerReadyOptional,
    ReadySlotState.blocked => switch (slot.blocker) {
      ReadyBlocker.locationService => strings.timerReadyLocationServicesOff,
      ReadyBlocker.locationPermission ||
      ReadyBlocker.locationSettings => strings.timerReadyLocationOff,
      ReadyBlocker.bluetoothOff => strings.timerReadyBluetoothOff,
      ReadyBlocker.bluetoothPermission ||
      ReadyBlocker.bluetoothSettings => strings.timerReadyBluetoothBlocked,
      // A blocked slot always carries a reason; null can only mean the rules
      // grew a case and forgot one, and "not answering" is the least wrong
      // thing to say about hardware in that position.
      ReadyBlocker.deviceUnreachable || null => strings.timerReadyUnreachable,
    },
  };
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

/// Charge when the device reports it, the plain status when it does not. An
/// adapter powered by the car has nothing to say here, and a zero would read
/// as empty rather than as silent.
String _batteryOr(AppStrings strings, ReadySlot slot, String fallback) {
  final DeviceBattery? battery = slot.battery;
  if (battery == null) return fallback;
  return strings.timerReadyCharge(battery.percent);
}
