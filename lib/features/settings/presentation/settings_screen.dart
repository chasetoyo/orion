import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import 'about_settings_screen.dart';
import 'account_settings_screen.dart';
import 'appearance_settings_screen.dart';
import 'devices_settings_screen.dart';
import 'widgets/settings_list.dart';

/// Settings: an index of what can be configured, one page per group.
///
/// Who is driving lives in the menu's Profile, so nothing here competes with
/// it.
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
        children: <Widget>[
          RlListRow(
            label: strings.settingsAppearance,
            glyph: RlGlyphs.appearance,
            subtitle: strings.settingsAppearanceSubtitle,
            onTap: () => navigator.push(AppearanceSettingsScreen.route()),
          ),
          RlListRow(
            label: strings.settingsRecording,
            glyph: RlGlyphs.plug,
            subtitle: strings.settingsRecordingSubtitle,
            onTap: () => navigator.push(DevicesSettingsScreen.route()),
          ),
          RlListRow(
            label: strings.settingsAccount,
            glyph: RlGlyphs.key,
            subtitle: strings.settingsAccountSubtitle,
            onTap: () => navigator.push(AccountSettingsScreen.route()),
          ),
          RlListRow(
            label: strings.settingsAbout,
            glyph: RlGlyphs.info,
            subtitle: strings.settingsAboutSubtitle,
            onTap: () => navigator.push(AboutSettingsScreen.route()),
          ),
        ],
      ),
    );
  }
}
