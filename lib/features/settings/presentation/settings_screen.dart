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
import '../../obd/presentation/obd_channels_screen.dart';
import 'about_settings_screen.dart';
import 'account_settings_screen.dart';
import 'appearance_settings_screen.dart';

/// Settings: an index, not a screen of controls.
///
/// Each row leads to the page that owns that group of settings, so the
/// configurable thing is always one level down from the choice of what to
/// configure. Recording has only one page worth of content today — the OBD
/// channels — so it goes straight there rather than through a page holding a
/// single row.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final NavigatorState navigator = Navigator.of(context);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsTitle, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.sm,
          ),
          children: <Widget>[
            RlListRow(
              label: strings.settingsAppearance,
              subtitle: strings.settingsAppearanceSubtitle,
              icon: Icons.contrast_rounded,
              onTap: () => navigator.push(AppearanceSettingsScreen.route()),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.settingsRecording,
              subtitle: strings.settingsRecordingSubtitle,
              icon: Icons.data_object_rounded,
              onTap: () => navigator.push(ObdChannelsScreen.route()),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.settingsAccount,
              subtitle: strings.settingsAccountSubtitle,
              icon: Icons.person_outline_rounded,
              onTap: () => navigator.push(AccountSettingsScreen.route()),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.settingsAbout,
              subtitle: strings.settingsAboutSubtitle,
              icon: Icons.info_outline_rounded,
              onTap: () => navigator.push(AboutSettingsScreen.route()),
            ),
          ],
        ),
      ),
    );
  }
}
