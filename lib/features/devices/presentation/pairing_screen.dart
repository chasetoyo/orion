import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_service.dart';
import '../../../services/bluetooth/discovered_device.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/pairing_controller.dart';

/// Scans for one kind of device and pairs the one the driver taps.
///
/// Pops with the created [ApiDevice] so the list can show the new card without
/// a round trip.
class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({required this.type, super.key});

  static Route<ApiDevice> route(ApiDeviceType type) =>
      MaterialPageRoute<ApiDevice>(builder: (_) => PairingScreen(type: type));

  final ApiDeviceType type;

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(pairingControllerProvider(widget.type).notifier).start(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final PairingState pairing = ref.watch(
      pairingControllerProvider(widget.type),
    );

    // Popping is a side effect of reaching `paired`, so it belongs in a
    // listener rather than in build, which can run more than once per state.
    ref.listen<PairingState>(pairingControllerProvider(widget.type), (
      PairingState? previous,
      PairingState next,
    ) {
      final ApiDevice? paired = next.paired;
      if (paired != null && previous?.paired == null && mounted) {
        Navigator.of(context).pop(paired);
      }
    });

    return RlScaffold(
      appBar: RlAppBar(title: strings.pairingTitle, showBackButton: true),
      body: RlPageWidth(
        child: switch (pairing.stage) {
          PairingStage.blocked => _Blocked(
            availability: pairing.availability,
            type: widget.type,
          ),
          _ => _ScanBody(state: pairing, type: widget.type),
        },
      ),
    );
  }
}

/// Bluetooth is off, or the permission was refused.
class _Blocked extends ConsumerWidget {
  const _Blocked({required this.availability, required this.type});

  final BluetoothAvailability availability;
  final ApiDeviceType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final PairingController controller = ref.read(
      pairingControllerProvider(type).notifier,
    );

    final bool isAdapterOff = availability == BluetoothAvailability.adapterOff;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            isAdapterOff
                ? strings.pairingAdapterOffTitle
                : strings.pairingPermissionTitle,
            style: context.typography.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            isAdapterOff
                ? strings.pairingAdapterOffBody
                : strings.pairingPermissionBody,
            style: context.typography.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          if (availability.isRequestable)
            RlButton(
              label: strings.pairingPermissionAllow,
              onPressed: controller.requestPermission,
            )
          else if (!isAdapterOff)
            // Denied for good: the system will not show a prompt again, so the
            // only way forward is settings.
            RlButton(
              label: strings.pairingPermissionSettings,
              variant: RlButtonVariant.secondary,
              onPressed: controller.openSettings,
            )
          else
            RlButton(
              label: strings.actionRetry,
              variant: RlButtonVariant.secondary,
              onPressed: controller.start,
            ),
        ],
      ),
    );
  }
}

class _ScanBody extends ConsumerWidget {
  const _ScanBody({required this.state, required this.type});

  final PairingState state;
  final ApiDeviceType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final PairingController controller = ref.read(
      pairingControllerProvider(type).notifier,
    );
    final bool busy =
        state.stage == PairingStage.connecting ||
        state.stage == PairingStage.registering;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (state.failure != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.md,
              AppSpacing.gutter,
              0,
            ),
            child: RlNotice(message: state.failure!.describe(strings)),
          ),

        Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: Text(
            switch (state.stage) {
              PairingStage.scanning => strings.pairingScanningLabel,
              PairingStage.connecting ||
              PairingStage.registering => strings.pairingConnectingLabel(
                state.connectingTo?.displayName ?? '',
              ),
              _ => strings.pairingRescanAction,
            },
            style: context.typography.labelMedium?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
        ),

        Expanded(
          child: state.found.isEmpty
              ? RlEmptyState(
                  icon: Icons.bluetooth_searching_rounded,
                  title: strings.pairingNoDevicesTitle,
                  message: strings.pairingNoDevicesBody,
                  actionLabel: strings.pairingRescanAction,
                  onAction: busy ? null : controller.rescan,
                )
              : ListView.separated(
                  itemCount: state.found.length,
                  separatorBuilder: (BuildContext context, int _) => Divider(
                    height: 1,
                    indent: AppSpacing.gutter,
                    endIndent: AppSpacing.gutter,
                    color: context.palette.hairline,
                  ),
                  itemBuilder: (BuildContext context, int index) {
                    final DiscoveredDevice device = state.found[index];
                    return RlEntrance(
                      key: ValueKey<String>(device.platformId),
                      index: index,
                      child: RlListRow(
                        label: device.displayName,
                        icon: Icons.bluetooth_rounded,
                        value: strings.pairingSignalLabel(device.rssi),
                        // Every row is disabled while one is connecting: two
                        // links opening at once is how a BLE stack ends up
                        // refusing both.
                        onTap: busy ? null : () => controller.pair(device),
                      ),
                    );
                  },
                ),
        ),

        if (!busy && state.found.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            child: RlButton(
              label: strings.pairingRescanAction,
              variant: RlButtonVariant.ghost,
              onPressed: controller.rescan,
            ),
          ),
      ],
    );
  }
}
