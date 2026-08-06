import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_switch_row.dart';
import '../../lap_timer/application/start_warning_preference.dart';
import '../../obd/presentation/obd_channels_screen.dart';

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
    final AppPalette palette = context.palette;
    final bool warn = ref.watch(warnBeforeStartProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsRecording, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.sm,
          ),
          children: <Widget>[
            RlSwitchRow(
              label: strings.settingsWarnBeforeStart,
              subtitle: strings.settingsWarnBeforeStartSubtitle,
              value: warn,
              onChanged: (bool value) =>
                  ref.read(warnBeforeStartProvider.notifier).set(value: value),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.obdChannelsTitle,
              subtitle: strings.settingsObdChannelsSubtitle,
              icon: Icons.data_object_rounded,
              onTap: () =>
                  Navigator.of(context).push(ObdChannelsScreen.route()),
            ),
          ],
        ),
      ),
    );
  }
}
