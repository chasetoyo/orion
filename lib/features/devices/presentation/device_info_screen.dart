import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_information.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import 'device_label.dart';

/// What one device says it is, as a table.
///
/// Split off the GPS and OBD-II screens deliberately. Those answer the question a
/// driver actually arrives with — is this thing reachable, what is its charge,
/// has it got a fix — and a dozen rows of revisions and serials underneath it
/// buried the answer. These are still one tap away, for the times someone is
/// reading them out to support.
class DeviceInfoScreen extends ConsumerWidget {
  const DeviceInfoScreen({required this.device, super.key});

  static Route<void> route(ApiDevice device) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'device_info'),
    builder: (_) => DeviceInfoScreen(device: device),
  );

  final ApiDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final DeviceInformation? info =
        (ref.watch(deviceInformationProvider).valueOrNull ??
        const <String, DeviceInformation>{})[device.hardwareId];

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.devicesInfoTitle,
        eyebrow: deviceLabel(strings, device.deviceType, device.deviceName),
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: <Widget>[
          RlPageWidth(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
              ),
              child: RlCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xs,
                ),
                child: _InfoTable(device: device, info: info),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the device *is*, one icon-led row apiece: the name it goes by, and for
/// a GPS device, whatever it published about itself.
///
/// Nothing here is a reading. Charge, link and GPS are on the screen this was
/// opened from, which is where someone checks whether they can go out and
/// record a lap; a serial number is never part of that question. What is left
/// is true whether or not the device is answering right now, which is why no
/// row on this screen changes when the link drops.
class _InfoTable extends StatelessWidget {
  const _InfoTable({required this.device, this.info});

  final ApiDevice device;
  final DeviceInformation? info;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final bool isGps = device.deviceType.isGps;

    final List<Widget> rows = <Widget>[
      _InfoRow(
        icon: Icons.label_outline_rounded,
        tone: palette.inkMuted,
        label: strings.devicesNameLabel,
        value: device.deviceName,
      ),
    ];

    if (isGps) {
      // Only what the device actually published. A row reading "--" beside
      // "Hardware revision" forever would state that we know the revision and
      // it is blank, when the truth is this unit does not carry that
      // characteristic — and every field in the service is optional.
      final DeviceInformation published = info ?? const DeviceInformation();
      for (final (IconData icon, String label, String? value)
          in <(IconData, String, String?)>[
            (
              Icons.devices_other_rounded,
              strings.devicesModelLabel,
              published.modelNumber,
            ),
            (
              Icons.tag_rounded,
              strings.devicesSerialNumberLabel,
              published.serialNumber,
            ),
            (
              Icons.system_update_alt_rounded,
              strings.devicesFirmwareLabel,
              published.firmwareRevision,
            ),
            (
              Icons.memory_rounded,
              strings.devicesHardwareLabel,
              published.hardwareRevision,
            ),
            (
              Icons.factory_rounded,
              strings.devicesManufacturerLabel,
              published.manufacturer,
            ),
          ]) {
        rows.add(
          _InfoRow(
            icon: icon,
            // Muted throughout: these are facts, not status. Tinting them the
            // way the link and battery rows are tinted would invent a
            // good/bad reading where there is none.
            tone: palette.inkMuted,
            label: label,
            value: value ?? strings.devicesValuePlaceholder,
          ),
        );
      }
    }

    return Column(
      children: <Widget>[
        for (int i = 0; i < rows.length; i++) ...<Widget>[
          if (i > 0) Divider(height: 1, color: palette.hairline),
          rows[i],
        ],
      ],
    );
  }
}

/// One fact about the device: a tinted icon, what it is, and its current
/// value in full contrast — the number a driver is here to read.
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color tone;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: tone),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: context.typography.bodyMedium?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: context.typography.bodyMedium?.copyWith(
                color: palette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
