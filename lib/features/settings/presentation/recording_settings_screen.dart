import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_switch_row.dart';
import '../../lap_timer/application/session_readiness.dart';
import '../../lap_timer/application/start_warning_preference.dart';
import '../../lap_timer/presentation/widgets/ready_tile.dart';
import '../../obd/presentation/obd_channels_screen.dart';
import 'gps_source_settings_screen.dart';
import 'widgets/settings_list.dart';

/// What a session records, and what it says before it starts.
///
/// The Settings hub's other rows each lead to a page that owns a group of
/// settings; this one used to jump straight into the OBD channel editor,
/// which left the warning preference with nowhere to live.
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
          const _GpsSourceRow(),
          RlSwitchRow(
            label: strings.settingsWarnBeforeStart,
            value: warn,
            onChanged: (bool value) =>
                ref.read(warnBeforeStartProvider.notifier).set(value: value),
          ),
          RlListRow(
            label: strings.obdChannelsTitle,
            icon: Icons.data_object_rounded,
            onTap: () => Navigator.of(context).push(ObdChannelsScreen.route()),
          ),
        ],
      ),
    );
  }
}

/// The card is `ReadyTile`, verbatim — the same "source, tone, accuracy" the
/// lap timer already shows for the GPS slot, reused here as the door into
/// [GpsSourceSettingsScreen] rather than redrawn for a second screen.
class _GpsSourceRow extends ConsumerWidget {
  const _GpsSourceRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ReadyTile(
      slot: ref.watch(sessionReadinessProvider).gps,
      onTap: () => Navigator.of(context).push(GpsSourceSettingsScreen.route()),
    );
  }
}
