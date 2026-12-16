import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_refresh_control.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_swipe_action.dart';
import '../application/device_connection_controller.dart';
import '../application/devices_controller.dart';
import 'device_detail_screen.dart';
import 'device_kind_screen.dart';
import 'widgets/bluetooth_gate.dart';
import 'widgets/device_card.dart';

/// The paired-device list, reached from the drawer.
///
/// A pushed route rather than a fourth tab: `ShellTab` is for the three things
/// a driver moves between during a session, and pairing hardware is not one of
/// them.
class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const DevicesScreen());

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  @override
  void initState() {
    super.initState();
    // Post-frame rather than in bootstrap: the endpoint needs a bearer token,
    // and at bootstrap the auth gate hasn't decided whether anyone is signed
    // in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(devicesControllerProvider.notifier).load());
    });
  }

  Future<void> _addDevice() async {
    final NavigatorState navigator = Navigator.of(context);
    // Before the kind screen, not after: asking which device is being paired
    // and only then admitting the radio is off wastes the one answer we got.
    if (!await ensureBluetoothReady(context, ref) || !mounted) return;

    // The kind screen owns the rest of the flow — picking a type, scanning,
    // pairing — and only pops once a device exists, so this is one push and
    // one wait rather than a hand-off between two routes.
    //
    // What it pops is ignored on purpose: `DevicesController.pairVerified`
    // already put the device in the list, the cache and the pairing mirror
    // the instant it was paired, so the card is on screen before this returns
    // and nothing here needs a round trip either.
    await navigator.push(DeviceKindScreen.route(paired: _pairedTypes));
  }

  Future<void> _confirmRemove(ApiDevice device) async {
    final AppStrings strings = context.strings;

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.devicesRemoveSheetTitle,
      message: strings.devicesRemoveSheetBody(device.deviceName),
      confirmLabel: strings.devicesRemoveConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    // Dismissal returns null, not false.
    if (confirmed != true || !mounted) return;

    final DeviceRemoval removal = await ref
        .read(devicesControllerProvider.notifier)
        .remove(device);

    // A failure is reported inline by the notice above the list, driven by
    // state — nothing to do here.
    if (removal.didRemove) {
      ref
          .read(deviceConnectionControllerProvider.notifier)
          .forget(device.hardwareId);
    }
  }

  /// Types the account already holds. Perseus permits one of each, so these
  /// are the rows the kind sheet greys out and, when every type is here, the
  /// reason there is nothing left to add.
  Set<ApiDeviceType> get _pairedTypes => <ApiDeviceType>{
    for (final ApiDevice device in ref.read(devicesControllerProvider).devices)
      device.deviceType,
  };

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final DevicesState devices = ref.watch(devicesControllerProvider);
    // Nothing left to pair. The gate is a courtesy — the server is the rule,
    // and another phone can pair between this one's last fetch and its POST —
    // but it keeps a driver from walking into a refusal we already know about.
    final bool canAdd = !pairableDeviceTypes.every(
      (ApiDeviceType type) =>
          devices.devices.any((ApiDevice d) => d.deviceType == type),
    );
    // The empty state carries its own "Add device" button, so the floating one
    // would be a second affordance for a single action. Show one or the other:
    // the empty state's button while there is no list, the FAB once there is
    // one for it to sit above.
    final bool isEmpty = devices.devices.isEmpty && devices.hasLoaded;

    // Best-effort: a link-state stream that hasn't emitted yet must not hold
    // up the list, which is already waiting on the network.
    final Map<String, DeviceLinkState> links =
        ref.watch(deviceLinkStatesProvider).valueOrNull ??
        const <String, DeviceLinkState>{};

    final Map<String, DeviceBattery> batteries =
        ref.watch(deviceBatteryProvider).valueOrNull ??
        const <String, DeviceBattery>{};

    return RlScaffold(
      appBar: RlAppBar(title: strings.devicesTitle, showBackButton: true),
      body: Column(
        children: <Widget>[
          Expanded(
            child: CustomScrollView(
              // RlRefreshControl needs genuine overscroll, which the default
              // ClampingScrollPhysics on Android never produces.
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: <Widget>[
                RlRefreshControl(
                  onRefresh: () => ref
                      .read(devicesControllerProvider.notifier)
                      .refreshManually(),
                ),

                // The refresh control collapses to nothing at rest, so without
                // this the first card sits flush under the app bar.
                // Left out for the empty state, which should centre in the full
                // height rather than the height less this gap.
                if (!isEmpty)
                  const SliverPadding(
                    padding: EdgeInsets.only(top: AppSpacing.md),
                  ),

                if (devices.failure != null)
                  SliverToBoxAdapter(
                    child: RlPageWidth(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.gutter,
                          AppSpacing.md,
                          AppSpacing.gutter,
                          0,
                        ),
                        child: RlNotice(
                          message: devices.failure!.describe(strings),
                        ),
                      ),
                    ),
                  ),

                // A queued pairing or unpairing the server refused when it finally
                // reached it. Reported here rather than where it happened, because
                // where it happened was days ago and probably a paddock.
                if (devices.queueFailure != null)
                  SliverToBoxAdapter(
                    child: RlPageWidth(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.gutter,
                          AppSpacing.md,
                          AppSpacing.gutter,
                          0,
                        ),
                        child: RlNotice(
                          message: strings.devicesQueueRejected(
                            devices.queueFailure!.describe(strings),
                          ),
                          actionLabel: strings.actionClose,
                          onAction: () => ref
                              .read(devicesControllerProvider.notifier)
                              .clearQueueFailure(),
                        ),
                      ),
                    ),
                  ),

                if (devices.removalFailure != null)
                  SliverToBoxAdapter(
                    child: RlPageWidth(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: AppSpacing.gutter,
                          right: AppSpacing.gutter,
                          bottom: AppSpacing.gutter,
                        ),
                        child: RlNotice(message: strings.devicesRemoveFailed),
                      ),
                    ),
                  ),

                if (isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: RlEmptyState(
                      icon: Icons.bluetooth_rounded,
                      title: strings.devicesEmptyTitle,
                      message: strings.devicesEmptyBody,
                      actionLabel: strings.devicesAddAction,
                      onAction: canAdd ? _addDevice : null,
                    ),
                  )
                else
                  RlSliverPageWidth(
                    sliver: SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutter,
                      ),
                      sliver: SliverList.separated(
                        itemCount: devices.devices.length,
                        separatorBuilder: (BuildContext context, int _) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (BuildContext context, int index) {
                          final ApiDevice device = devices.devices[index];
                          return RlEntrance(
                            // Keyed by identity, not position: rows are removed,
                            // and Flutter reuses elements by index.
                            key: ValueKey<String>(device.id),
                            index: index,
                            child: RlSwipeAction(
                              actionLabel: strings.devicesRemoveConfirm,
                              onTriggered: () => _confirmRemove(device),
                              child: DeviceCard(
                                device: device,
                                linkState:
                                    links[device.hardwareId] ??
                                    DeviceLinkState.disconnected,
                                battery: batteries[device.hardwareId],
                                pendingSync: devices.isPending(device),
                                onTap: () => Navigator.of(
                                  context,
                                ).push(DeviceDetailScreen.route(device)),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                if (!isEmpty && devices.devices.isNotEmpty)
                  SliverToBoxAdapter(
                    child: RlPageWidth(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          AppSpacing.lg,
                          AppSpacing.xl,
                          AppSpacing.lg,
                        ),
                        child: Text(
                          strings.devicesSwipeHint,
                          style: context.typography.bodySmall?.copyWith(
                            color: context.palette.inkFaint,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // The one action on the page, pinned: a floating button hid the last
          // card and gave a list of two a lot of empty canvas to float over.
          if (!isEmpty)
            RlPageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.sm,
                  AppSpacing.gutter,
                  AppSpacing.xl,
                ),
                // Null disables it, rather than opening a picker with every
                // row greyed out.
                child: RlButton(
                  label: strings.devicesAddAction,
                  onPressed: canAdd ? _addDevice : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
