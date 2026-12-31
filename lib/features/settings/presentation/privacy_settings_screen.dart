import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/analytics/usage_sharing_controller.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_switch_row.dart';
import 'widgets/settings_list.dart';

/// Whether the app may report how it is used, and its crashes.
class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'privacy_settings'),
    builder: (_) => const PrivacySettingsScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsPrivacy, showBackButton: true),
      body: SettingsList(
        children: <Widget>[
          RlSwitchRow(
            label: strings.settingsShareUsage,
            subtitle: strings.settingsShareUsageDetail,
            value: ref.watch(usageSharingProvider) ?? false,
            onChanged: (bool enabled) =>
                ref.read(usageSharingProvider.notifier).set(enabled: enabled),
          ),
        ],
      ),
    );
  }
}
