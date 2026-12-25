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
import '../../../devices/presentation/device_label.dart';
import '../../../settings/application/units_controller.dart';
import '../../application/session_readiness.dart';

/// One line of the pre-flight check: what covers this input, and how well.
///
/// Tinted from the link colours rather than the delta ones. Green-for-faster
/// and red-for-slower belong to lap timing and mean something precise there;
/// borrowing them for "connected" would put four different greens on a
/// driver's screen in one session. The GPS and OBD-II screens paint connection
/// state in the same colours, so one fact reads the same in both places.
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
    // Slow enough to read as breathing rather than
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
  /// tree. Whether to actually animate is decided in `build` instead.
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
    final String? charge = readySlotChargeLine(strings, slot);
    final String? quality = gpsQualityLine(
      strings,
      ref.watch(unitsProvider),
      slot,
    );

    final String detail = <String?>[
      readySlotStatusLine(strings, slot),
      charge,
      quality,
    ].whereType<String>().join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Icon(readySlotIcon(slot.kind), size: 20, color: palette.inkMuted),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              switch (slot.kind) {
                ReadySlotKind.gps => strings.timerReadyGps,
                ReadySlotKind.vehicle => strings.obdTitle,
              },
              style: context.typography.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // A dot rather than a coloured border: the state is the
                    // only thing here that changes, so it is the only thing
                    // that carries colour.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: tone,
                        shape: BoxShape.circle,
                      ),
                      child: const SizedBox.square(dimension: 7),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        readySlotTitle(strings, slot),
                        style: context.typography.bodyMedium?.copyWith(
                          color: tone,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    style: context.typography.labelSmall?.copyWith(
                      color: palette.inkMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          RlGlyph(RlGlyphs.chevronRight, size: 16, color: palette.inkMuted),
        ],
      ),
    );
  }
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
  ReadySlotState.absent => palette.inkFaint,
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
      ReadySlotState.acquiring => strings.timerReadyNoFix,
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

/// Charge, for hardware that reports it and is actually ready.
String? readySlotChargeLine(AppStrings strings, ReadySlot slot) {
  if (!slot.isReady || slot.usesPhone) return null;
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
