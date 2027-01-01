import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_switch_row.dart';
import '../application/pause_when_stopped_controller.dart';
import 'widgets/settings_list.dart';

/// How a circuit session behaves while it is being recorded.
class CircuitSettingsScreen extends ConsumerWidget {
  const CircuitSettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'circuit_settings'),
    builder: (_) => const CircuitSettingsScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsCircuit, showBackButton: true),
      body: SettingsList(
        children: <Widget>[
          RlSwitchRow(
            label: strings.settingsPauseWhenStopped,
            subtitle: strings.settingsPauseWhenStoppedDetail,
            value: ref.watch(pauseWhenStoppedProvider),
            onChanged: (bool enabled) => ref
                .read(pauseWhenStoppedProvider.notifier)
                .set(enabled: enabled),
          ),
        ],
      ),
    );
  }
}
