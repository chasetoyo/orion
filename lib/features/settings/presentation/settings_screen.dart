import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_nav_card.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import 'about_settings_screen.dart';
import 'account_settings_screen.dart';
import 'appearance_settings_screen.dart';
import 'circuit_settings_screen.dart';
import 'privacy_settings_screen.dart';
import 'report_problem_screen.dart';

/// Settings: an index of what can be configured, one page per group.
///
/// Who is driving and what they record with are the menu's Profile and
/// Devices, so nothing here competes with them.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'settings'),
    builder: (_) => const SettingsScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    final List<RlNavCard> cards = <RlNavCard>[
      RlNavCard(
        title: strings.settingsAppearance,
        glyph: RlGlyphs.appearance,
        subtitle: strings.settingsAppearanceSubtitle,
        onTap: () => navigator.push(AppearanceSettingsScreen.route()),
      ),
      RlNavCard(
        title: strings.settingsCircuit,
        icon: Icons.timer_outlined,
        subtitle: strings.settingsCircuitSubtitle,
        onTap: () => navigator.push(CircuitSettingsScreen.route()),
      ),
      RlNavCard(
        title: strings.settingsAccount,
        glyph: RlGlyphs.key,
        subtitle: strings.settingsAccountSubtitle,
        onTap: () => navigator.push(AccountSettingsScreen.route()),
      ),
      RlNavCard(
        title: strings.settingsPrivacy,
        icon: Icons.privacy_tip_outlined,
        subtitle: strings.settingsPrivacySubtitle,
        onTap: () => navigator.push(PrivacySettingsScreen.route()),
      ),
      RlNavCard(
        title: strings.reportProblemTitle,
        icon: Icons.flag_outlined,
        subtitle: strings.reportProblemSubtitle,
        onTap: () => navigator.push(ReportProblemScreen.route()),
      ),
      RlNavCard(
        title: strings.settingsAbout,
        glyph: RlGlyphs.infoAbout,
        subtitle: strings.settingsAboutSubtitle,
        onTap: () => navigator.push(AboutSettingsScreen.route()),
      ),
    ];

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsTitle, showBackButton: true),
      body: RlPageWidth(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.lg + AppSpacing.xxs,
            AppSpacing.page,
            AppSpacing.xxl,
          ),
          itemCount: cards.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, int i) => cards[i],
        ),
      ),
    );
  }
}
