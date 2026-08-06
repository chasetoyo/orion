import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/bluetooth/bluetooth_providers.dart';
import '../../../../services/location/location_providers.dart';
import '../../../../services/location/location_service.dart';
import '../../../../services/telemetry/telemetry_providers.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_card.dart';
import '../../../devices/application/device_connection_controller.dart';
import '../../../devices/presentation/widgets/device_card.dart';
import '../../application/gps_preview.dart';
import '../../application/session_readiness.dart';

/// The one thing standing between the driver and a green flag, and the button
/// that clears it.
///
/// **Why this is a card on the page and not the pairing screen.** A driver with
/// a RaceBox already on their account does not need to pair it again — they
/// need Bluetooth switched on, or a permission granted, or the logger woken up.
/// Sending them to a scan list to be told that is two screens of detour to
/// reach a sentence that fits here, next to the tile that is already amber.
///
/// Pairing is still where an *unpaired* slot leads. That case has nothing to
/// say here, because there is no device to talk about yet.
class PreflightBlocker extends ConsumerStatefulWidget {
  const PreflightBlocker({required this.slot, super.key});

  final ReadySlot slot;

  @override
  ConsumerState<PreflightBlocker> createState() => _PreflightBlockerState();
}

class _PreflightBlockerState extends ConsumerState<PreflightBlocker> {
  /// Reconnecting scans for twelve seconds. Without this the button looks
  /// dead for the whole window and gets pressed again, which starts a second
  /// scan that cancels the first.
  bool _busy = false;

  ReadyBlocker get _blocker =>
      widget.slot.blocker ?? ReadyBlocker.deviceUnreachable;

  @override
  Widget build(BuildContext context) {
    // Watched, not read on demand: the controller is autoDispose, so a bare
    // `ref.read` in the button's handler would build it, start the connect,
    // and tear it down again before the attempt could finish.
    ref.watch(deviceConnectionControllerProvider);

    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String device = DeviceCard.typeLabel(strings, widget.slot.type);

    final (String title, String body) = switch (_blocker) {
      ReadyBlocker.locationPermission || ReadyBlocker.locationSettings => (
        strings.lapTimerPermissionTitle,
        strings.lapTimerPermissionBody,
      ),
      ReadyBlocker.locationService => (
        strings.timerBlockLocationServiceTitle,
        strings.timerBlockLocationServiceBody,
      ),
      ReadyBlocker.bluetoothOff => (
        strings.timerBlockBluetoothOffTitle,
        strings.timerBlockBluetoothOffBody(device),
      ),
      ReadyBlocker.bluetoothPermission || ReadyBlocker.bluetoothSettings => (
        strings.timerBlockBluetoothDeniedTitle,
        strings.timerBlockBluetoothDeniedBody(device),
      ),
      ReadyBlocker.deviceUnreachable => (
        strings.timerBlockUnreachableTitle(device),
        strings.timerBlockUnreachableBody,
      ),
    };

    return RlCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: context.typography.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            body,
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          RlButton(
            label: _actionLabel(strings),
            isBusy: _busy,
            onPressed: _act,
          ),
          // The second way out, and for a driver at a track with a flat logger
          // it is the one that matters: a session recorded at 1 Hz beats a
          // session not recorded.
          if (_offersPhoneGps) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            RlButton(
              label: strings.timerBlockUsePhoneGps,
              variant: RlButtonVariant.ghost,
              onPressed: () =>
                  ref.read(phoneGpsOverrideProvider.notifier).set(value: true),
            ),
          ],
        ],
      ),
    );
  }

  /// Offered only where it is actually an answer: a GPS slot held up by a
  /// logger or its radio. It fixes nothing about a refused location permission
  /// — the phone needs that permission to be the fallback at all.
  bool get _offersPhoneGps =>
      widget.slot.kind == ReadySlotKind.gps &&
      widget.slot.isPaired &&
      !widget.slot.usesPhone;

  String _actionLabel(AppStrings strings) => switch (_blocker) {
    ReadyBlocker.locationPermission => strings.lapTimerPermissionAllow,
    ReadyBlocker.locationSettings ||
    ReadyBlocker.locationService ||
    ReadyBlocker.bluetoothSettings => strings.lapTimerPermissionSettings,
    ReadyBlocker.bluetoothPermission => strings.timerBlockAllowBluetooth,
    ReadyBlocker.bluetoothOff => strings.timerBlockCheckAgain,
    ReadyBlocker.deviceUnreachable => strings.timerBlockTryAgain,
  };

  Future<void> _act() async {
    setState(() => _busy = true);
    try {
      switch (_blocker) {
        case ReadyBlocker.locationPermission:
          await _askForLocation();
        case ReadyBlocker.locationSettings:
          await ref.read(locationServiceProvider).openAppSettings();
        case ReadyBlocker.locationService:
          await ref.read(locationServiceProvider).openLocationSettings();
        case ReadyBlocker.bluetoothSettings:
          await ref.read(bluetoothServiceProvider).openAppSettings();
        case ReadyBlocker.bluetoothPermission:
          await ref.read(bluetoothServiceProvider).request();
        case ReadyBlocker.bluetoothOff:
          break;
        case ReadyBlocker.deviceUnreachable:
          await _reconnect();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }

    if (!mounted) return;
    // Every branch above changes something only the platform can report, so
    // every branch re-asks. Cheap, and the alternative is a card that sits
    // there after the thing it describes has been fixed.
    ref
      ..invalidate(locationAvailabilityProvider)
      ..invalidate(bluetoothAvailabilityProvider);
  }

  /// A foreground-only grant that survives the escalation means no prompt was
  /// shown and none ever will be: Android 11+ only takes the background tier
  /// from the app's settings page, and iOS will not re-ask once Always has been
  /// declined. Settings is the only route left, and the button has to take it
  /// rather than sit there looking like it did nothing.
  Future<void> _askForLocation() async {
    final LocationService service = ref.read(locationServiceProvider);
    final LocationAvailability before = await service.availability();
    final LocationAvailability after = await service.requestAlways();
    if (after == LocationAvailability.grantedWhileInUse && after == before) {
      await service.openAppSettings();
    }
  }

  /// Opens the standby link the pre-flight check reads, then lets the preview
  /// stream take it — a device that answers here is one a session can find.
  Future<void> _reconnect() async {
    final String? hardwareId = widget.slot.hardwareId;
    if (hardwareId == null) return;
    await ref
        .read(deviceConnectionControllerProvider.notifier)
        .connect(hardwareId, widget.slot.type);
    if (mounted) ref.invalidate(gpsPreviewProvider);
  }
}
