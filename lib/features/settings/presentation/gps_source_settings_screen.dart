import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_device.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/location/location_service.dart';
import '../../../services/telemetry/telemetry_providers.dart';
import '../../../services/telemetry/telemetry_source.dart';
import '../../../widgets/rl_app_bar.dart';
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
import '../../devices/presentation/widgets/device_actions.dart';
import '../../devices/presentation/widgets/device_card.dart';
import '../../lap_timer/application/location_access.dart';
import '../../lap_timer/application/session_readiness.dart';
import '../../lap_timer/presentation/widgets/ready_tile.dart';
import '../application/units_controller.dart';

/// Where a session's GPS comes from, and whether that choice is a live one.
///
/// Two tiles at the top, and below them the whole of whichever one is chosen.
/// The tiles are the only thing on the page that does not change: picking a
/// receiver takes a second and is done rarely, while "is this good enough to go
/// out on" is the question a driver comes back to before every session, so the
/// card answering it gets the room.
///
/// Choosing the RaceBox brings the device with it — its charge, its link, and
/// the rows that reach it, inspect it or unpair it, which is everything the
/// devices tab used to offer for this receiver. Choosing the phone takes all of
/// that away again, because a logger's battery is not a fact about the handset
/// that is recording. With nothing paired the tile is still selectable, and the
/// body becomes the offer to pair one.
///
/// Everything it reads comes off [SessionReadiness], the same value the lap
/// timer's pre-flight tile reads, because this screen is where that tile sends
/// a driver and the two must never disagree about what ready looks like.
class GpsSourceSettingsScreen extends ConsumerWidget {
  const GpsSourceSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const GpsSourceSettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final GpsSourcePreference preference = ref.watch(
      gpsSourcePreferenceProvider,
    );
    final ReadySlot gps = ref.watch(sessionReadinessProvider).gps;
    final bool paired = ref.watch(pairedRaceBoxProvider) != null;

    // Held for the screen's lifetime, not the RaceBox tab's. The device list is
    // autoDispose, and [PairedDeviceActions] only exists while that tab is
    // showing — so without this, flicking between phone and RaceBox threw the
    // fetched list away and re-fetched it on every switch.
    ref.watch(devicesControllerProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.gpsSourceTitle, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.xs,
            AppSpacing.gutter,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            _SourceTiles(preference: preference, paired: paired),
            // Everything below the tiles belongs to the source above them. A
            // RaceBox's charge and its Remove button have no business on screen
            // while the phone is the thing recording, and the phone's
            // permission notice has none while the logger is.
            if (preference == GpsSourcePreference.raceBox && !paired)
              const _NoRaceBox()
            else ...<Widget>[
              // The notice sits directly under the choice it is about, and
              // above the card — it explains why the figures below it are
              // dashes, which is no use read afterwards.
              _LocationBlockerNotice(gps: gps),
              const SizedBox(height: AppSpacing.xl),
              _LiveCard(gps: gps),
              if (preference == GpsSourcePreference.raceBox) ...<Widget>[
                const SizedBox(height: AppSpacing.xl),
                const PairedDeviceActions(type: ApiDeviceType.raceBoxMini),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// The choice itself: two tiles, side by side, the whole of each one a target.
class _SourceTiles extends ConsumerWidget {
  const _SourceTiles({required this.preference, required this.paired});

  final GpsSourcePreference preference;
  final bool paired;

  /// Choosing the phone is the one place location permission is asked for as a
  /// direct result of a driver's decision, rather than discovered later on a
  /// blocked pre-flight tile.
  Future<void> _selectPhone(WidgetRef ref) async {
    await ref
        .read(gpsSourcePreferenceProvider.notifier)
        .set(GpsSourcePreference.phone);

    final LocationService service = ref.read(locationServiceProvider);
    final LocationAvailability availability = await service.availability();
    if (availability.isRequestable) {
      await service.request();
    }
    ref.invalidate(locationAvailabilityProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: RlOptionTile(
              icon: Icons.smartphone_rounded,
              label: strings.timerReadyPhoneGps,
              detail: strings.gpsSourcePhoneRate,
              selected: preference == GpsSourcePreference.phone,
              onTap: () => _selectPhone(ref),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: RlOptionTile(
              icon: Icons.satellite_alt_rounded,
              label: DeviceCard.typeLabel(strings, ApiDeviceType.raceBoxMini),
              // The rate is a promise about data that will arrive; with
              // nothing paired there is no device to make it, so the tile
              // says what is actually true instead.
              detail: paired
                  ? strings.gpsSourceRaceBoxRate
                  : strings.timerReadyNotPaired,
              selected: preference == GpsSourcePreference.raceBox,
              // Selectable with nothing paired, which used to be forbidden. The
              // tile is a question about what a driver wants to record from,
              // and "the logger I am about to pair" is a real answer — the body
              // below then offers the pairing rather than the tile swallowing
              // the tap and doing nothing.
              onTap: () => ref
                  .read(gpsSourcePreferenceProvider.notifier)
                  .set(GpsSourcePreference.raceBox),
            ),
          ),
        ],
      ),
    );
  }
}

/// The RaceBox tab with no RaceBox behind it.
///
/// Deliberately the whole body rather than a notice above a card of dashes: a
/// receiver that does not exist has no accuracy, no satellites and no charge,
/// and three dashes in a panel invite a driver to work out why. One sentence
/// and the button that fixes it.
class _NoRaceBox extends ConsumerWidget {
  const _NoRaceBox();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: RlEmptyState(
        icon: Icons.satellite_alt_rounded,
        title: strings.gpsSourceNoRaceBoxTitle,
        message: strings.gpsSourceNoRaceBoxBody,
        actionLabel: strings.devicesPairAction(
          DeviceCard.typeLabel(strings, ApiDeviceType.raceBoxMini),
        ),
        // Straight into the scan. There is only one kind of device this tile
        // could mean, so asking which one to look for would be a screen with a
        // single row on it.
        onAction: () =>
            pairDeviceOfType(context, ref, ApiDeviceType.raceBoxMini),
      ),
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

    final _GpsReadout readout = _GpsReadout.of(gps);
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
              // Only where there is a battery to report. The handset has one
              // too, but its charge is the phone's own business and the OS
              // already says so in the status bar — here it would be a figure
              // that has nothing to do with the receiver being described. A
              // logger's charge is the one thing on this card a driver acts on
              // in the paddock rather than on track.
              if (batteryLine(strings, gps)
                  case final String charge) ...<Widget>[
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: RlReadoutTile(
                    icon: Icons.battery_full_rounded,
                    value: charge,
                    label: strings.devicesBatteryLabel,
                  ),
                ),
              ],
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
  const _GpsReadout({required this.state, required this.quality});

  factory _GpsReadout.of(ReadySlot slot) => _GpsReadout(
    state: slot.state,
    // Only a ready slot's figures describe a fix that is still arriving.
    // Below that they are the last thing the receiver said before it stopped
    // saying anything, which is worse than a dash.
    quality: slot.isReady ? slot.quality : null,
  );

  final ReadySlotState state;
  final GpsQuality? quality;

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
      ReadySlotState.blocked || ReadySlotState.absent => palette.linkDown,
    };
  }

  String status(AppStrings strings) {
    if (isWeak) return strings.gpsStatusWeakFix;
    return switch (state) {
      ReadySlotState.ready => strings.devicesStatusConnected,
      ReadySlotState.connecting => strings.devicesStatusConnecting,
      ReadySlotState.acquiring => strings.gpsStatusAcquiring,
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
      quality?.satellites?.toString() ?? strings.gpsValueUnknown;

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
