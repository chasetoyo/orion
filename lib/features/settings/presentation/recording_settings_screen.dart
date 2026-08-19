import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/bluetooth/bluetooth_providers.dart';
import '../../../services/obd/obd_channel.dart';
import '../../../services/obd/obd_providers.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_status_dot.dart';
import '../../../widgets/rl_switch_row.dart';
import '../../lap_timer/application/session_readiness.dart';
import '../../lap_timer/application/start_warning_preference.dart';
import '../../lap_timer/presentation/widgets/ready_tile.dart';
import '../../obd/presentation/obd_channels_screen.dart';
import '../application/units_controller.dart';
import 'gps_source_settings_screen.dart';
import 'widgets/settings_list.dart';

/// What a session records, and what it says before it starts.
///
/// Two doors and a switch. Each door carries the state of what is behind it —
/// which receiver, which adapter, and a dot in its link tone — so the driver
/// who opened this page to check something can usually close it again without
/// going any further.
class RecordingSettingsScreen extends ConsumerWidget {
  const RecordingSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const RecordingSettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final bool warn = ref.watch(warnBeforeStartProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsRecording, showBackButton: true),
      body: SettingsList(
        children: <Widget>[
          const _GpsRow(),
          const _EngineChannelsRow(),
          RlSwitchRow(
            label: strings.settingsWarnBeforeStart,
            value: warn,
            onChanged: (bool value) =>
                ref.read(warnBeforeStartProvider.notifier).set(value: value),
          ),
        ],
      ),
    );
  }
}

/// The way into [GpsSourceSettingsScreen], reading the same slot that screen
/// resolves in full.
class _GpsRow extends ConsumerWidget {
  const _GpsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ReadySlot gps = ref.watch(sessionReadinessProvider).gps;

    return RlListRow(
      label: strings.timerReadyGps,
      icon: Icons.satellite_alt_rounded,
      subtitle: readySlotTitle(strings, gps),
      value: gpsQualityLine(strings, ref.watch(unitsProvider), gps),
      trailing: _LinkTrailing(
        tone: readySlotTone(context.palette, gps),
        working: gps.isWorking,
      ),
      onTap: () => Navigator.of(context).push(GpsSourceSettingsScreen.route()),
    );
  }
}

/// The way into [ObdChannelsScreen], with the count that decides how often
/// each of those channels actually gets read.
class _EngineChannelsRow extends ConsumerWidget {
  const _EngineChannelsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ReadySlot vehicle = ref.watch(sessionReadinessProvider).vehicle;

    final List<ObdChannel> selected = ref.watch(obdChannelsProvider);
    final List<ObdChannel> catalogue = ref
        .watch(bluetoothServiceProvider)
        .standardObdChannels;
    final int total =
        catalogue.length +
        selected.where((ObdChannel c) => !c.isStandard).length;

    return RlListRow(
      label: strings.obdChannelsTitle,
      icon: Icons.data_object_rounded,
      subtitle: vehicle.isPaired
          ? readySlotTitle(strings, vehicle)
          : strings.obdAdapterNotPaired,
      value: strings.obdChannelsOnValue(selected.length, total),
      trailing: _LinkTrailing(
        tone: readySlotTone(context.palette, vehicle),
        working: vehicle.isWorking,
      ),
      onTap: () => Navigator.of(context).push(ObdChannelsScreen.route()),
    );
  }
}

/// A link dot in front of the chevron the row would have drawn anyway.
///
/// Supplying a trailing widget replaces [RlListRow]'s own affordance, so the
/// chevron is put back by hand — without it the row stops looking like
/// something that opens.
class _LinkTrailing extends StatelessWidget {
  const _LinkTrailing({required this.tone, required this.working});

  final Color tone;
  final bool working;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlStatusDot(color: tone, pulsing: working),
        const SizedBox(width: AppSpacing.sm),
        Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: context.palette.inkFaint,
        ),
      ],
    );
  }
}
