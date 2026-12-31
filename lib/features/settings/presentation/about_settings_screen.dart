import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/legal_links.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/app_info/app_info_providers.dart';
import '../../../services/app_info/app_info_service.dart';
import '../../../services/diagnostics/app_log.dart';
import '../../../services/export/export_providers.dart';
import '../../../services/links/link_providers.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_logo.dart';
import '../../../widgets/rl_scaffold.dart';
import 'widgets/settings_link_row.dart';
import 'widgets/settings_list.dart';
import 'widgets/settings_outcome_sheet.dart';

/// What the app is: the documents it's governed by, and the build in hand.
class AboutSettingsScreen extends ConsumerWidget {
  const AboutSettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'about_settings'),
    builder: (_) => const AboutSettingsScreen(),
  );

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

  /// [context] is the row's own, because the share sheet points at it.
  Future<void> _shareLog(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final RenderBox row = context.findRenderObject()! as RenderBox;
    final Result<void> result = await ref
        .read(fileExporterProvider)
        .shareTextFile(
          fileName: 'orion-log.txt',
          contents: ref.read(appLogProvider).read(),
          originRect: row.localToGlobal(Offset.zero) & row.size,
        );
    if (result case Err<void>(:final AppFailure failure) when context.mounted) {
      await showSettingsOutcomeSheet(
        context,
        title: failure.title(strings),
        message: failure.detail(strings),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<AppInfo> appInfo = ref.watch(appInfoProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsAbout, showBackButton: true),
      body: SettingsList(
        header: _AboutHeader(appInfo: appInfo),
        children: <Widget>[
          SettingsLinkRow(
            label: strings.settingsAboutLegalNotice,
            icon: Icons.description_outlined,
            onTap: () => _openLink(context, ref, LegalLinks.legalNotice),
          ),
          SettingsLinkRow(
            label: strings.settingsAboutTermsOfService,
            icon: Icons.gavel_rounded,
            onTap: () => _openLink(context, ref, LegalLinks.termsOfService),
          ),
          SettingsLinkRow(
            label: strings.settingsAboutPrivacyPolicy,
            icon: Icons.privacy_tip_outlined,
            onTap: () => _openLink(context, ref, LegalLinks.privacyPolicy),
          ),
          SettingsLinkRow(
            label: strings.settingsAboutCaliforniaPrivacyNotice,
            icon: Icons.shield_outlined,
            onTap: () =>
                _openLink(context, ref, LegalLinks.californiaPrivacyNotice),
          ),
          Builder(
            builder: (BuildContext rowContext) => SettingsLinkRow(
              label: strings.settingsAboutShareLog,
              icon: Icons.article_outlined,
              onTap: () => _shareLog(rowContext, ref),
            ),
          ),
        ],
      ),
    );
  }
}

/// The mark, the name and the build, centred above the documents.
class _AboutHeader extends StatelessWidget {
  const _AboutHeader({required this.appInfo});

  final AsyncValue<AppInfo> appInfo;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final AppInfo? info = appInfo.valueOrNull;

    return Column(
      children: <Widget>[
        const RlLogoMark(size: 56),
        const SizedBox(height: AppSpacing.md),
        Text(strings.appName, style: context.typography.titleLarge),
        // Reserved even while the build loads, so the list below does not
        // jump when the number arrives.
        const SizedBox(height: AppSpacing.xxs),
        SizedBox(
          height: 20,
          child: info == null
              ? null
              : Text(
                  strings.settingsAboutVersionLabel(
                    info.version,
                    info.buildNumber,
                  ),
                  style: context.typography.bodySmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
        ),
      ],
    );
  }
}
