import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/legal_links.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/app_info/app_info_providers.dart';
import '../../../services/app_info/app_info_service.dart';
import '../../../services/links/link_providers.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import 'widgets/settings_link_row.dart';
import 'widgets/settings_outcome_sheet.dart';

/// What the app is: the documents it's governed by, and the build in hand.
class AboutSettingsScreen extends ConsumerWidget {
  const AboutSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const AboutSettingsScreen());

  Future<void> _openLink(
    BuildContext context,
    WidgetRef ref,
    String url,
  ) async {
    final AppStrings strings = context.strings;
    final bool opened = await ref
        .read(linkServiceProvider)
        .open(Uri.parse(url));
    if (!opened && context.mounted) {
      await showSettingsOutcomeSheet(
        context,
        title: strings.errorTitle,
        message: strings.settingsAboutLinkFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final AsyncValue<AppInfo> appInfo = ref.watch(appInfoProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsAbout, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.sm,
          ),
          children: <Widget>[
            SettingsLinkRow(
              label: strings.settingsAboutLegalNotice,
              icon: Icons.description_outlined,
              onTap: () => _openLink(context, ref, LegalLinks.legalNotice),
            ),
            Divider(color: palette.hairline),
            SettingsLinkRow(
              label: strings.settingsAboutTermsOfService,
              icon: Icons.gavel_rounded,
              onTap: () => _openLink(context, ref, LegalLinks.termsOfService),
            ),
            Divider(color: palette.hairline),
            SettingsLinkRow(
              label: strings.settingsAboutPrivacyPolicy,
              icon: Icons.privacy_tip_outlined,
              onTap: () => _openLink(context, ref, LegalLinks.privacyPolicy),
            ),
            Divider(color: palette.hairline),
            SettingsLinkRow(
              label: strings.settingsAboutCaliforniaPrivacyNotice,
              icon: Icons.shield_outlined,
              onTap: () =>
                  _openLink(context, ref, LegalLinks.californiaPrivacyNotice),
            ),

            const SizedBox(height: AppSpacing.xl),
            _AboutFooter(appInfo: appInfo),
          ],
        ),
      ),
    );
  }
}

/// App name and build, centred at the foot of the list.
class _AboutFooter extends StatelessWidget {
  const _AboutFooter({required this.appInfo});

  final AsyncValue<AppInfo> appInfo;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final AppInfo? info = appInfo.valueOrNull;

    return Column(
      children: <Widget>[
        Text(
          strings.appName,
          style: context.typography.labelMedium?.copyWith(
            color: palette.inkFaint,
          ),
        ),
        if (info != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            strings.settingsAboutVersionLabel(info.version, info.buildNumber),
            style: context.typography.labelSmall?.copyWith(
              color: palette.inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ],
    );
  }
}
