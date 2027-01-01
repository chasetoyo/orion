import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/bluetooth/device_gps_signal.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/location/location_service.dart';
import '../../../services/telemetry/paired_gps_device.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_option_tile.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_readout_tile.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_signal_bars.dart';
import '../../../widgets/rl_status_dot.dart';
import '../../devices/application/device_navigation.dart';
import '../../devices/application/devices_controller.dart';
import '../../devices/presentation/device_label.dart';
import '../../devices/presentation/widgets/device_actions.dart';
import '../../devices/presentation/widgets/device_battery_readout.dart';
import '../../devices/presentation/widgets/device_queue_notice.dart';
import '../../lap_timer/application/location_access.dart';
import '../../lap_timer/application/session_readiness.dart';
import '../application/units_controller.dart';

/// Where a session's GPS comes from, and whether that choice is a live one.
///
/// Two tabs at the top, and below them the whole of whichever one is open.
/// **Opening a tab only looks.** A receiver that is not in use carries a button
/// that switches to it, and the tab of the one in use says so, so checking on a
/// device can never quietly change what a session records from.
///
/// The device tab is named for whatever is paired. It brings the device with it — its charge, its link, and the
/// rows that reach it, inspect it or unpair it. With nothing paired its body
/// becomes the offer to pair one.
///
/// The figures come off [gpsSlotOfProvider], which for the receiver in use is
/// the same slot the lap timer's pre-flight tile reads: this screen is where
/// that tile sends a driver, and the two must never disagree about ready.
class GpsSourceSettingsScreen extends ConsumerStatefulWidget {
  const GpsSourceSettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'gps_source_settings'),
    builder: (_) => const GpsSourceSettingsScreen(),
  );

  @override
  ConsumerState<GpsSourceSettingsScreen> createState() =>
      _GpsSourceSettingsScreenState();
}

class _GpsSourceSettingsScreenState
    extends ConsumerState<GpsSourceSettingsScreen> {
  /// The tab the driver opened, or null to stay on the receiver in use.
  GpsSourcePreference? _opened;

  @override
  void initState() {
    super.initState();
    // On every visit: this is the only place a GPS device paired or removed on
    // another phone gets noticed. Post-frame, because a provider must not be
    // written to during another widget's build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(devicesControllerProvider.notifier).load());
    });
  }

  /// Choosing the phone is the one place location permission is asked for as a
  /// direct result of a driver's decision, rather than discovered later on a
  /// blocked pre-flight tile.
  Future<void> _use(GpsSourcePreference source) async {
    await ref.read(gpsSourcePreferenceProvider.notifier).set(source);
    if (source != GpsSourcePreference.phone || !mounted) return;

    final LocationService service = ref.read(locationServiceProvider);
    final LocationAvailability availability = await service.availability();
    if (availability.isRequestable) await service.request();
    if (mounted) ref.invalidate(locationAvailabilityProvider);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final GpsSourcePreference inUse = ref.watch(gpsSourceInUseProvider);
    final GpsSourcePreference opened = _opened ?? inUse;
    final ReadySlot gps = ref.watch(gpsSlotOfProvider(opened));
    final PairedGpsDevice? device = ref.watch(pairedGpsDeviceProvider);
    final bool nothingPaired =
        opened == GpsSourcePreference.device && device == null;

    return RlScaffold(
      appBar: RlAppBar(title: strings.gpsSourceTitle, showBackButton: true),
      body: RlPageWidth(
        child: CustomScrollView(
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.section,
                AppSpacing.gutter,
                AppSpacing.xxl,
              ),
              sliver: SliverList.list(
                children: <Widget>[
                  const DeviceQueueNotice(),
                  _SourceTabs(
                    opened: opened,
                    inUse: inUse,
                    device: device,
                    onOpen: (GpsSourcePreference source) =>
                        setState(() => _opened = source),
                  ),
                  // Everything below the tabs belongs to the open one: a device's
                  // Remove button has no business under the phone's figures.
                  if (!nothingPaired) ...<Widget>[
                    // The notice sits directly under the choice it is about, and
                    // above the card — it explains why the figures below it are
                    // dashes, which is no use read afterwards.
                    _LocationBlockerNotice(gps: gps),
                    const SizedBox(height: AppSpacing.xl),
                    _LiveCard(gps: gps),
                    if (opened != inUse) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      RlButton(
                        label: opened == GpsSourcePreference.phone
                            ? strings.timerPhoneGpsConfirm
                            : strings.gpsSourceUse(
                                deviceLabel(strings, device!.type, device.name),
                              ),
                        onPressed: () => _use(opened),
                      ),
                    ],
                    if (opened == GpsSourcePreference.device) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      PairedDeviceActions(hardwareId: device!.hardwareId),
                    ],
                  ],
                ],
              ),
            ),
            if (nothingPaired)
              const RlSliverScreenCenter(child: _NoGpsDevice()),
          ],
        ),
      ),
    );
  }
}

/// One tab per receiver, side by side, with the one in use marked.
class _SourceTabs extends StatelessWidget {
  const _SourceTabs({
    required this.opened,
    required this.inUse,
    required this.device,
    required this.onOpen,
  });

  final GpsSourcePreference opened;
  final GpsSourcePreference inUse;
  final PairedGpsDevice? device;
  final ValueChanged<GpsSourcePreference> onOpen;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    final PairedGpsDevice? device = this.device;

    String detail(GpsSourcePreference source, String rate) =>
        source == inUse ? strings.gpsSourceInUse(rate) : rate;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: RlOptionTile(
              icon: Icons.smartphone_rounded,
              label: strings.timerReadyPhoneGps,
              detail: detail(
                GpsSourcePreference.phone,
                strings.gpsSourcePhoneRate,
              ),
              selected: opened == GpsSourcePreference.phone,
              onTap: () => onOpen(GpsSourcePreference.phone),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: RlOptionTile(
              icon: Icons.satellite_alt_rounded,
              label: device == null
                  ? strings.gpsSourceDevice
                  : deviceLabel(strings, device.type, device.name),
              // The rate is a promise about data that will arrive; with
              // nothing paired there is no device to make it.
              detail: device == null
                  ? strings.timerReadyNotPaired
                  : detail(
                      GpsSourcePreference.device,
                      device.type == ApiDeviceType.dragy
                          ? strings.gpsSourceDragyRate
                          : strings.gpsSourceRaceBoxRate,
                    ),
              selected: opened == GpsSourcePreference.device,
              onTap: () => onOpen(GpsSourcePreference.device),
            ),
          ),
        ],
      ),
    );
  }
}

/// The device tab with nothing paired behind it.
///
/// Deliberately the whole body rather than a notice above a card of dashes: a
/// receiver that does not exist has no accuracy, no satellites and no charge,
/// and three dashes in a panel invite a driver to work out why. One sentence
/// and the button that fixes it.
class _NoGpsDevice extends ConsumerWidget {
  const _NoGpsDevice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return RlEmptyState(
      icon: Icons.satellite_alt_rounded,
      title: strings.gpsSourceNoDeviceTitle,
      message: strings.gpsSourceNoDeviceBody,
      actionLabel: strings.gpsSourcePairAction,
      onAction: () => pairGpsDevice(context, ref),
    );
  }
}

/// What the chosen receiver is managing, in one panel.
///
/// The accuracy figure is the headline because it is the number that decides
/// whether a lap will be timed to the metre or to the car length. Everything
/// else on the card exists to explain it: the status says whether it is even
/// arriving, the bars and the satellite count say why it is what it is.
class _LiveCard extends ConsumerWidget {
  const _LiveCard({required this.gps});

  final ReadySlot gps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);

    // A receiver still looking for a fix already sends its satellite count.
    final int? acquiringSatellites =
        gps.usesPhone || gps.state != ReadySlotState.acquiring
        ? null
        : ref.watch(
            deviceGpsSignalProvider.select(
              (AsyncValue<Map<String, DeviceGpsSignal>> signals) =>
                  signals.valueOrNull?[gps.hardwareId]?.satellites,
            ),
          );

    final _GpsReadout readout = _GpsReadout.of(
      gps,
      acquiringSatellites: acquiringSatellites,
    );
    // Charge needs a link, not a fix: it arrives in every packet.
    final bool isLinked = gps.isReady || gps.state == ReadySlotState.acquiring;
    final Color tone = readout.tone(palette);

    final String accuracy = readout.accuracyLine(strings, units);
    final bool hasAccuracy = readout.quality?.accuracyM != null;

    return RlCard(
      variant: RlCardVariant.panel,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              RlStatusDot(color: tone, pulsing: readout.isWorking),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  readout.status(strings),
                  style: context.typography.labelLarge?.copyWith(color: tone),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // Charge rides in the corner, beside the status it depends on.
              // The handset has one too, but its charge is the phone's own
              // business and the OS already says so in the status bar — here it
              // would be a figure about something other than the receiver being
              // described. A logger that is not connected keeps the empty gauge
              // and drops the number, so the card admits it has no reading
              // instead of leaving the last one standing.
              // One that is reporting and sends no charge has no battery: a
              // RaceBox Micro runs off the car.
              if (!gps.usesPhone &&
                  gps.isPaired &&
                  (!gps.isReady || gps.battery != null)) ...<Widget>[
                const SizedBox(width: AppSpacing.md),
                DeviceBatteryReadout(
                  battery: isLinked ? gps.battery : null,
                  compact: true,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // Tabular figures, and deliberately never wrapped: this
                    // ticks on every fix, and a value that reflowed its own
                    // card as the last digit changed would be unreadable.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        accuracy,
                        maxLines: 1,
                        softWrap: false,
                        style: AppTypography.numeric(
                          size: 52,
                          weight: FontWeight.w600,
                          color: !hasAccuracy
                              ? palette.inkFaint
                              : readout.isWeak
                              ? palette.linkPending
                              : palette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      strings.gpsAccuracyLabel.toUpperCase(),
                      style: context.typography.labelSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              RlSignalBars(
                lit: readout.bars,
                color: tone,
                semanticLabel: strings.gpsSignalSemantics(
                  readout.bars,
                  RlSignalBars.barCount,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: <Widget>[
              Expanded(
                child: RlReadoutTile(
                  icon: Icons.satellite_alt_rounded,
                  value: readout.satellitesLine(strings),
                  label: strings.gpsSatellitesLabel,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: RlReadoutTile(
                  icon: Icons.my_location_rounded,
                  value: readout.fixLine(strings),
                  label: strings.gpsFixLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The whole card's copy, derived from one slot.
///
/// Pulled out as a value rather than computed inline so the state table in the
/// design handoff can be read straight off it — and so the same rules produce
/// the accuracy colour, the status tone and the bar count instead of three
/// nearly-identical switches drifting apart.
@immutable
class _GpsReadout {
  const _GpsReadout({
    required this.state,
    required this.quality,
    required this.satellites,
  });

  factory _GpsReadout.of(
    ReadySlot slot, {
    required int? acquiringSatellites,
  }) => _GpsReadout(
    state: slot.state,
    satellites: slot.isReady ? slot.quality?.satellites : acquiringSatellites,
    // Only a ready slot's figures describe a fix that is still arriving.
    // Below that they are the last thing the receiver said before it stopped
    // saying anything, which is worse than a dash.
    quality: slot.isReady ? slot.quality : null,
  );

  final ReadySlotState state;
  final GpsQuality? quality;

  /// The count to print, which a receiver has before it has a fix. [quality]
  /// still decides the bars and the weak-fix warning.
  final int? satellites;

  /// Below this the receiver is trilaterating off too little to be trusted at
  /// track speeds — enough for a map, not enough for a start line.
  static const int _weakFixSatellites = 8;

  bool get isWorking =>
      state == ReadySlotState.connecting ||
      state == ReadySlotState.acquiring ||
      isWeak;

  /// A fix that exists but is being held up by too few satellites. Never true
  /// on the phone, which does not report a count at all.
  bool get isWeak {
    final int? satellites = quality?.satellites;
    return satellites != null && satellites < _weakFixSatellites;
  }

  Color tone(AppPalette palette) {
    if (isWeak) return palette.linkPending;
    return switch (state) {
      ReadySlotState.ready => palette.linkUp,
      ReadySlotState.connecting ||
      ReadySlotState.acquiring => palette.linkPending,
      ReadySlotState.resting ||
      ReadySlotState.blocked ||
      ReadySlotState.absent => palette.linkDown,
    };
  }

  String status(AppStrings strings) {
    if (isWeak) return strings.gpsStatusWeakFix;
    return switch (state) {
      ReadySlotState.ready => strings.devicesStatusConnected,
      ReadySlotState.connecting => strings.devicesStatusConnecting,
      ReadySlotState.acquiring => strings.gpsStatusAcquiring,
      ReadySlotState.resting ||
      ReadySlotState.blocked ||
      ReadySlotState.absent => strings.gpsStatusNotConnected,
    };
  }

  /// Satellites in view, mapped onto five bars.
  ///
  /// The phone reports no count, so a ready handset is given the middle of the
  /// meter — the honest position for a receiver that is working and will not
  /// say how well.
  int get bars {
    if (state != ReadySlotState.ready) return 0;
    final int? satellites = quality?.satellites;
    if (satellites == null) return 3;
    if (satellites >= 20) return 5;
    if (satellites >= 14) return 4;
    if (satellites >= 10) return 3;
    if (satellites >= 6) return 2;
    return 1;
  }

  String accuracyLine(AppStrings strings, UnitSystem units) {
    final int? accuracyM = quality?.accuracyM;
    if (accuracyM == null) return strings.gpsValueUnknown;
    return units == UnitSystem.metric
        ? strings.timerReadyAccuracyMetres(accuracyM)
        : strings.timerReadyAccuracyFeet(
            Distance.fromMetres(accuracyM.toDouble()).feet.round(),
          );
  }

  String satellitesLine(AppStrings strings) =>
      satellites?.toString() ?? strings.gpsValueUnknown;

  /// Only ever two answers worth printing. A receiver that has not produced a
  /// fix has no dimensionality to report, and one holding a handful of
  /// satellites is solving for position without altitude.
  String fixLine(AppStrings strings) {
    if (state != ReadySlotState.ready) return strings.gpsValueUnknown;
    return isWeak ? strings.gpsFixTwoD : strings.gpsFixThreeD;
  }
}

/// The one thing on this screen the driver can actually fix from here.
///
/// Kept as a notice with its own action rather than folded into the card's
/// status line: "Not connected" is a fact, and a refused permission is a fact
/// with a button attached.
class _LocationBlockerNotice extends ConsumerWidget {
  const _LocationBlockerNotice({required this.gps});

  final ReadySlot gps;

  Future<void> _resolve(WidgetRef ref, ReadyBlocker blocker) async {
    await clearLocationBlock(ref.read(locationServiceProvider), blocker);
    ref.invalidate(locationAvailabilityProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ReadyBlocker? blocker = gps.usesPhone ? gps.blocker : null;
    if (!isLocationBlocker(blocker)) return const SizedBox.shrink();

    final AppStrings strings = context.strings;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: RlNotice(
        message: blocker == ReadyBlocker.locationService
            ? strings.timerPhoneGpsNeedsService
            : strings.timerPhoneGpsNeedsPermission,
        actionLabel: blocker == ReadyBlocker.locationPermission
            ? strings.timerPhoneGpsAllow
            : strings.timerPhoneGpsSettings,
        onAction: () => _resolve(ref, blocker!),
      ),
    );
  }
}
