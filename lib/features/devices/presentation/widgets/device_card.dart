import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_device.dart';
import '../../../../services/bluetooth/device_link.dart';
import '../../../../widgets/rl_chip.dart';

/// One paired device: what it is, how to identify it, and whether we can talk
/// to it right now.
class DeviceCard extends StatelessWidget {
  const DeviceCard({required this.device, required this.linkState, super.key});

  final ApiDevice device;
  final DeviceLinkState linkState;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  device.deviceName,
                  style: context.typography.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  _typeLabel(strings, device.deviceType),
                  style: context.typography.bodySmall?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  // Labelled for what it actually is. A CoreBluetooth UUID
                  // shown as "MAC" is how the same value ends up meaning two
                  // different things on two platforms.
                  device.isMacAddress
                      ? strings.devicesMacLabel(device.hardwareId)
                      : strings.devicesIdentifierLabel(device.hardwareId),
                  style: context.typography.labelSmall?.copyWith(
                    color: context.palette.inkFaint,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          _LinkPill(state: linkState),
        ],
      ),
    );
  }

  static String _typeLabel(AppStrings strings, ApiDeviceType type) =>
      switch (type) {
        ApiDeviceType.raceBoxMini => strings.devicesTypeRaceBoxMini,
        ApiDeviceType.veepeak => strings.devicesTypeVeepeak,
        ApiDeviceType.unknown => strings.devicesTypeUnknown,
      };
}

class _LinkPill extends StatelessWidget {
  const _LinkPill({required this.state});

  final DeviceLinkState state;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final (String label, Color tone, IconData icon) = switch (state) {
      DeviceLinkState.connected => (
        strings.devicesStatusConnected,
        palette.linkUp,
        Icons.bluetooth_connected_rounded,
      ),
      DeviceLinkState.connecting => (
        strings.devicesStatusConnecting,
        palette.linkPending,
        Icons.bluetooth_searching_rounded,
      ),
      DeviceLinkState.disconnected => (
        strings.devicesStatusDisconnected,
        palette.linkDown,
        Icons.bluetooth_disabled_rounded,
      ),
    };

    return RlChip.status(label: label, tone: tone, icon: icon);
  }
}
