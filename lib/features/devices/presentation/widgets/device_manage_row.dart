import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_device.dart';
import '../../../../services/bluetooth/bluetooth_providers.dart';
import '../../../../services/bluetooth/device_link.dart';
import '../../../../services/obd/obd_providers.dart';
import '../../../../services/telemetry/telemetry_providers.dart';
import '../../../../widgets/rl_card.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_status_dot.dart';
import '../../application/device_navigation.dart';
import 'device_card.dart';

/// The hardware behind a settings screen, as one row.
///
/// GPS and OBD-II each own a settings screen now, and each of those screens
/// needs the same escape hatch: the device itself, where it can be inspected,
/// reconnected, unpaired — or paired for the first time. One row rather than a
/// scattering of buttons, because the answer to "what can I do about this
/// thing" should not depend on which of the two screens you happen to be on.
///
/// It reads the local pairing mirror rather than the fetched device list, so it
/// says the same thing at a circuit as it does at home.
class DeviceManageRow extends ConsumerWidget {
  const DeviceManageRow({required this.type, super.key});

  final ApiDeviceType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final String? hardwareId = switch (type) {
      ApiDeviceType.raceBoxMini => ref.watch(pairedRaceBoxProvider),
      ApiDeviceType.veepeak => ref.watch(pairedObdAdapterProvider),
      ApiDeviceType.unknown => null,
    };
    final String name = DeviceCard.typeLabel(strings, type);

    final DeviceLinkState? link = hardwareId == null
        ? null
        : (ref.watch(deviceLinkStatesProvider).valueOrNull ??
                  const <String, DeviceLinkState>{})[hardwareId] ??
              DeviceLinkState.disconnected;

    return RlCard(
      variant: RlCardVariant.panel,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: RlListRow(
        label: hardwareId == null ? strings.devicesPairAction(name) : name,
        icon: hardwareId == null
            ? Icons.add_link_rounded
            : Icons.memory_rounded,
        subtitle: link == null
            ? DeviceCard.roleLabel(strings, type)
            : _status(strings, link),
        trailing: link == null
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  RlStatusDot(
                    color: _tone(palette, link),
                    pulsing: link == DeviceLinkState.connecting,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: palette.inkFaint,
                  ),
                ],
              ),
        onTap: () => openDeviceOfType(context, ref, type),
      ),
    );
  }

  static String _status(AppStrings strings, DeviceLinkState link) =>
      switch (link) {
        DeviceLinkState.connected => strings.devicesStatusConnected,
        DeviceLinkState.connecting => strings.devicesStatusConnecting,
        DeviceLinkState.disconnected => strings.devicesStatusDisconnected,
      };

  static Color _tone(AppPalette palette, DeviceLinkState link) =>
      switch (link) {
        DeviceLinkState.connected => palette.linkUp,
        DeviceLinkState.connecting => palette.linkPending,
        DeviceLinkState.disconnected => palette.linkDown,
      };
}
