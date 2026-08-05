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

/// One input to a session: what covers it, and how well.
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

  /// Only ever running while connecting. A settled tile that keeps a ticker
  /// alive is a flat battery on a phone left in a cradle — and a
  /// `pumpAndSettle` that never returns.
  ///
  /// No `MediaQuery` read here: that requires an inherited-widget lookup,
  /// which cannot run from `initState` before the element has a place in the
  /// tree. Whether to actually animate is decided in `build` instead, same as
  /// `DeviceLinkPill`.
  void _syncPulse() {
    final bool shouldPulse = widget.slot.state == ReadySlotState.connecting;
    if (shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!shouldPulse && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color tone = switch (widget.slot.state) {
      ReadySlotState.ready => palette.linkUp,
      ReadySlotState.connecting => palette.linkPending,
      ReadySlotState.degraded => palette.linkPending,
      ReadySlotState.missing => palette.linkDown,
    };

    final Widget body = _Body(slot: widget.slot, tone: tone);

    final bool animate =
        widget.slot.state == ReadySlotState.connecting &&
        !MediaQuery.disableAnimationsOf(context);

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

/// What covers this slot — the hardware's name, or the fallback's.
String readySlotTitle(AppStrings strings, ReadySlot slot) {
  if (slot.state == ReadySlotState.degraded) {
    return strings.timerReadyPhoneGps;
  }
  if (!slot.isPaired) return strings.timerReadyNotPaired;
  return DeviceCard.typeLabel(strings, slot.type);
}

/// The second line: what it is doing, or what to do about it.
String readySlotDetail(AppStrings strings, ReadySlot slot) {
  return switch (slot.state) {
    ReadySlotState.ready => _batteryOr(
      strings,
      slot,
      strings.devicesStatusConnected,
    ),
    ReadySlotState.connecting => strings.devicesStatusConnecting,
    ReadySlotState.degraded => strings.timerReadyPhoneGpsDetail,
    ReadySlotState.missing when !slot.isPaired => strings.timerReadyTapToPair,
    ReadySlotState.missing => strings.devicesStatusDisconnected,
  };
}

/// What the receiver is managing: error radius, and satellites where they are
/// reported.
///
/// Null for the vehicle slot, which has no such thing, and for a GPS slot that
/// has produced no fix yet — that case says so in words instead, because "no
/// fix" is the answer a driver at the assembly area actually needs, and it is
/// the one that used to only surface as "Waiting for GPS…" once the session had
/// already started.
String? gpsQualityLine(AppStrings strings, UnitSystem units, ReadySlot slot) {
  if (slot.kind != ReadySlotKind.gps) return null;
  if (slot.state == ReadySlotState.missing && !slot.isPaired) return null;

  final GpsQuality? quality = slot.quality;
  if (quality == null) return strings.timerReadyNoFix;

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
