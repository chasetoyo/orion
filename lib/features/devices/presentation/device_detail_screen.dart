import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_battery.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../obd/presentation/obd_channels_screen.dart';
import '../application/device_connection_controller.dart';
import '../application/devices_controller.dart';
import 'pairing_screen.dart';
import 'widgets/device_battery_readout.dart';
import 'widgets/device_card.dart';
import 'widgets/device_link_pill.dart';

/// One device: what it is, whether we can reach it, and how to fix it if not.
///
/// Reached by tapping a card. Every device gets one now — before this, only an
/// OBD-II adapter was tappable, straight through to its channel list, so a
/// RaceBox that would not connect offered a driver nothing at all to do about
/// it.
class DeviceDetailScreen extends ConsumerWidget {
  const DeviceDetailScreen({required this.device, super.key});

  static Route<void> route(ApiDevice device) => MaterialPageRoute<void>(
    builder: (_) => DeviceDetailScreen(device: device),
  );

  final ApiDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final DeviceLinkState link =
        (ref.watch(deviceLinkStatesProvider).valueOrNull ??
            const <String, DeviceLinkState>{})[device.hardwareId] ??
        DeviceLinkState.disconnected;
    final DeviceConnectAttempt attempt =
        ref.watch(deviceConnectionControllerProvider)[device.hardwareId] ??
        const DeviceConnectAttempt();
    final DeviceBattery? battery =
        (ref.watch(deviceBatteryProvider).valueOrNull ??
        const <String, DeviceBattery>{})[device.hardwareId];

    return RlScaffold(
      appBar: RlAppBar(
        title: device.deviceName,
        eyebrow: strings.devicesDetailTitle,
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        children: <Widget>[
          RlPageWidth(
            child: _Identity(
              device: device,
              link: link,
              attempt: attempt,
              battery: battery,
            ),
          ),
          if (device.deviceType == ApiDeviceType.veepeak)
            RlPageWidth(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.lg),
                child: RlListRow(
                  label: strings.devicesChannelsAction,
                  icon: Icons.tune_rounded,
                  onTap: () =>
                      Navigator.of(context).push(ObdChannelsScreen.route()),
                ),
              ),
            ),
          RlPageWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.xl,
                AppSpacing.gutter,
                AppSpacing.xl,
              ),
              child: RlButton(
                label: strings.devicesRemoveConfirm,
                variant: RlButtonVariant.ghost,
                onPressed: () => _remove(context, ref),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Unpairs, then leaves — the card this screen describes is gone, and a
  /// detail screen for a device the account no longer holds is a dead end.
  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.devicesRemoveSheetTitle,
      message: strings.devicesRemoveSheetBody(device.deviceName),
      confirmLabel: strings.devicesRemoveConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;

    final DeviceRemoval removal = await ref
        .read(devicesControllerProvider.notifier)
        .remove(device);
    if (!removal.didRemove) return;

    ref
        .read(deviceConnectionControllerProvider.notifier)
        .forget(device.hardwareId);
    if (!removal.bondCleared) {
      messenger?.showSnackBar(
        SnackBar(content: Text(strings.devicesForgetHint)),
      );
    }
    navigator.pop();
  }
}

class _Identity extends ConsumerWidget {
  const _Identity({
    required this.device,
    required this.link,
    required this.attempt,
    this.battery,
  });

  final ApiDevice device;
  final DeviceLinkState link;
  final DeviceConnectAttempt attempt;

  /// Null for hardware that does not report charge, and for hardware that has
  /// not reported it yet.
  final DeviceBattery? battery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final bool busy = attempt.inProgress || link == DeviceLinkState.connecting;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  DeviceCard.typeLabel(strings, device.deviceType),
                  style: context.typography.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              DeviceLinkPill(state: link),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            switch (link) {
              DeviceLinkState.connected => strings.devicesConnectedLabel,
              DeviceLinkState.connecting => strings.devicesConnectingLabel,
              DeviceLinkState.disconnected => strings.devicesDisconnectedLabel,
            },
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),

          // Only ever for a device that has actually told us. Charge arrives in
          // the telemetry rather than in the advertisement, so hardware that
          // has never answered has no reading — and a placeholder in its place
          // would be a guess about the one number a driver would act on.
          if (battery != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            DeviceBatteryReadout(battery: battery!),
            if (battery!.isLow) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                strings.devicesBatteryLowHint,
                style: context.typography.bodySmall?.copyWith(
                  color: palette.warning,
                ),
              ),
            ],
          ],

          // Only ever the reason for an attempt that has finished. Leaving the
          // last failure on screen while a fresh one is running would have a
          // driver reading about the try before the one they are watching.
          if (attempt.failure != null && !busy) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            RlNotice(message: attempt.failure!.describe(strings)),
          ],

          if (!link.isConnected) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            RlButton(
              label: strings.devicesConnectAction,
              isBusy: busy,
              onPressed: () => ref
                  .read(deviceConnectionControllerProvider.notifier)
                  .connect(device.hardwareId, device.deviceType),
            ),
          ],

          // The repair path, offered only for the failure that can actually
          // mean the pairing is stale. Suggesting a re-pair for a device that
          // is simply switched off would teach drivers to unpair hardware that
          // was never broken.
          if (attempt.isMissing && !busy) ...<Widget>[
            const SizedBox(height: AppSpacing.xl),
            _StalePairing(device: device),
          ],
        ],
      ),
    );
  }
}

/// Unpair-and-rescan, for a device the radio can no longer recognise.
///
/// The case this exists for: a driver forgets the adapter in the phone's
/// Bluetooth settings. Neither a RaceBox nor a VEEPEAK encrypts its
/// characteristics, so no bond is needed to talk to either and no OS pairing
/// dialog stands in the way — but on iOS the identifier Orion recorded is a
/// Core Bluetooth UUID, which is a fact about that pairing rather than about
/// the device, and forgetting can retire it. The hardware is then sitting
/// there advertising and Orion cannot match it to the row on the account.
///
/// The only repair is a new identifier, which means a new pairing. Perseus
/// permits one device per type per account, so the old row has to go first or
/// the registration is refused as a duplicate.
class _StalePairing extends ConsumerWidget {
  const _StalePairing({required this.device});

  final ApiDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(strings.devicesRepairTitle, style: context.typography.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          strings.devicesRepairBody,
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        RlButton(
          label: strings.devicesRepairAction,
          variant: RlButtonVariant.secondary,
          onPressed: () => _repair(context, ref),
        ),
      ],
    );
  }

  Future<void> _repair(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.devicesRepairSheetTitle,
      message: strings.devicesRepairSheetBody(device.deviceName),
      confirmLabel: strings.devicesRepairConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;

    final DevicesController devices = ref.read(
      devicesControllerProvider.notifier,
    );

    // Server first, exactly as an ordinary removal is. If Perseus refuses, the
    // device is still paired and the pairing screen would only walk into a
    // duplicate — the list's own notice reports it.
    final DeviceRemoval removal = await devices.remove(device);
    if (!removal.didRemove) {
      navigator.pop();
      return;
    }
    ref
        .read(deviceConnectionControllerProvider.notifier)
        .forget(device.hardwareId);

    // Replaces this screen rather than stacking on it: the device it describes
    // no longer exists, so there is nothing to come back to.
    final ApiDevice? paired = await navigator.pushReplacement(
      PairingScreen.route(device.deviceType),
    );
    if (paired != null) await devices.addPaired(paired);
  }
}
