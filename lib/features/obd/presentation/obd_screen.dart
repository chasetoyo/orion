import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_link.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_status_dot.dart';
import '../../devices/application/device_navigation.dart';
import '../../devices/application/devices_controller.dart';
import '../../devices/presentation/widgets/device_actions.dart';
import '../../devices/presentation/widgets/device_queue_notice.dart';
import '../../lap_timer/application/session_readiness.dart';
import '../../lap_timer/presentation/widgets/ready_tile.dart';
import '../application/obd_channels_controller.dart';
import 'obd_channels_screen.dart';

/// The OBD-II end of a session: one adapter, and what it is being asked for.
///
/// The mirror of the GPS screen's device tab. With nothing paired there is
/// nothing here but the offer to pair — a panel describing an adapter that does
/// not exist would be a page of dashes. With one paired: the card that says
/// whether we can reach it, the way into the channel list, and the rows that
/// reach it, inspect it or unpair it.
///
/// The channels moved a level down rather than sitting under the card. They are
/// a long editable list and the adapter is one line of status, so a driver
/// checking "is the box awake" had to scroll past thirty switches to see the
/// three rows that would wake it.
class ObdScreen extends ConsumerStatefulWidget {
  const ObdScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'obd'),
    builder: (_) => const ObdScreen(),
  );

  @override
  ConsumerState<ObdScreen> createState() => _ObdScreenState();
}

class _ObdScreenState extends ConsumerState<ObdScreen> {
  @override
  void initState() {
    super.initState();
    // On every visit, for the same reason the GPS screen does it: nowhere else
    // would an adapter paired or removed on another phone be noticed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(devicesControllerProvider.notifier).load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? hardwareId = ref.watch(pairedObdAdapterProvider);

    return RlScaffold(
      appBar: RlAppBar(title: context.strings.obdTitle, showBackButton: true),
      body: RlPageWidth(
        child: hardwareId == null
            ? const _NoAdapter()
            : _Adapter(hardwareId: hardwareId),
      ),
    );
  }
}

/// The OBD-II screen with no adapter behind it.
class _NoAdapter extends ConsumerWidget {
  const _NoAdapter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return CustomScrollView(
      slivers: <Widget>[
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.section,
            AppSpacing.gutter,
            0,
          ),
          sliver: SliverToBoxAdapter(child: DeviceQueueNotice()),
        ),
        RlSliverScreenCenter(
          child: RlEmptyState(
            icon: Icons.directions_car_rounded,
            title: strings.obdAdapterNotPaired,
            message: strings.obdNoAdapterBody,
            actionLabel: strings.devicesPairAction(strings.devicesTypeAdapter),
            onAction: () => pairObdAdapter(context, ref),
          ),
        ),
      ],
    );
  }
}

/// The adapter, the channels it polls, and what can be done about it.
class _Adapter extends ConsumerWidget {
  const _Adapter({required this.hardwareId});

  final String hardwareId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ObdChannelsState channels = ref.watch(obdChannelsControllerProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.section,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        const DeviceQueueNotice(),
        const _AdapterCard(),
        const SizedBox(height: AppSpacing.xl),
        RlCard(
          variant: RlCardVariant.panel,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: RlListRow(
            label: strings.obdChannelsTitle,
            icon: Icons.tune_rounded,
            // The figure that decides how often each channel is actually read:
            // they go over one wire, one at a time.
            value: strings.obdChannelsOnValue(
              channels.selected.length,
              offeredObdChannelCount(
                selected: channels.selected,
                catalogue: channels.catalogue,
              ),
            ),
            onTap: () => Navigator.of(context).push(ObdChannelsScreen.route()),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        PairedDeviceActions(hardwareId: hardwareId),
      ],
    );
  }
}

/// Which adapter, and whether we can reach it.
///
/// Two facts and no figures. An ELM327 runs off the car and carries no battery
/// service, so the charge cell that sits on a RaceBox's card would be a
/// permanent dash here — a reading that never arrives reads as hardware that is
/// failing to report, not as hardware that has nothing to say.
class _AdapterCard extends ConsumerWidget {
  const _AdapterCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ReadySlot vehicle = ref.watch(sessionReadinessProvider).vehicle;

    // This card is about the adapter, which can be connected to a car that is
    // switched off.
    final bool linked =
        ref.watch(deviceLinkStatesProvider).valueOrNull?[vehicle.hardwareId] ==
        DeviceLinkState.connected;
    final Color tone = linked
        ? palette.linkUp
        : readySlotTone(palette, vehicle);
    final String status = switch (vehicle.state) {
      _ when linked => strings.devicesStatusConnected,
      ReadySlotState.ready => strings.devicesStatusConnected,
      ReadySlotState.connecting ||
      ReadySlotState.acquiring => strings.devicesStatusConnecting,
      ReadySlotState.resting ||
      ReadySlotState.blocked ||
      ReadySlotState.absent => strings.obdAdapterNotConnected,
    };

    return RlCard(
      variant: RlCardVariant.panel,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.surfaceRaised,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.lg),
              ),
            ),
            child: Icon(
              Icons.directions_car_rounded,
              size: 20,
              color: palette.ink,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  strings.devicesTypeAdapter,
                  style: context.typography.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    RlStatusDot(
                      color: tone,
                      size: 6,
                      pulsing: !linked && vehicle.isWorking,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        status.toUpperCase(),
                        style: context.typography.labelSmall?.copyWith(
                          color: tone,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
