import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../profile/presentation/widgets/profile_chip.dart';
import 'about_settings_screen.dart';
import 'account_settings_screen.dart';
import 'appearance_settings_screen.dart';
import 'devices_settings_screen.dart';
import 'widgets/settings_list.dart';

/// Settings: the driver, then an index of what can be configured.
///
/// The profile used to be its own destination in the title bar, beside this
/// one, which made "who is driving" and "how the app behaves" two doors to
/// choose between. It is one door now: the chip at the top says who the app is
/// recording for and leads to their profile, and each row below leads to the
/// page that owns that group of settings — so the configurable thing is always
/// one level down from the choice of what to configure.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsTitle, showBackButton: true),
      body: SettingsList(
        header: const ProfileChip(),
        children: <Widget>[
          RlListRow(
            label: strings.settingsAppearance,
            icon: Icons.contrast_rounded,
            onTap: () => navigator.push(AppearanceSettingsScreen.route()),
          ),
          RlListRow(
            label: strings.devicesTitle,
            icon: Icons.settings_input_component_outlined,
            onTap: () => navigator.push(DevicesSettingsScreen.route()),
          ),
          RlListRow(
            label: strings.settingsAccount,
            icon: Icons.person_outline_rounded,
            onTap: () => navigator.push(AccountSettingsScreen.route()),
          ),
          RlListRow(
            label: strings.settingsAbout,
            icon: Icons.info_outline_rounded,
            onTap: () => navigator.push(AboutSettingsScreen.route()),
          ),
        ],
      ),
    );
  }
}
