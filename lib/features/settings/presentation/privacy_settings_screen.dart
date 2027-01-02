import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/analytics/usage_sharing_controller.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_choice_row.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_switch_row.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/application/profile_visibility_controller.dart';
import '../../sharing/application/driver_lists.dart';
import '../../sharing/presentation/driver_list_screen.dart';

/// Who can see this driver's profile, who is blocked, and whether the app may
/// report how it is used.
class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'privacy_settings'),
    builder: (_) => const PrivacySettingsScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ApiProfile? profile = ref.watch(profileProvider).valueOrNull;

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsPrivacy, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.page,
            0,
            AppSpacing.page,
            AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: <Widget>[
            // Nothing to see without one.
            if (profile != null) _ProfileVisibility(profile: profile),
            RlSectionHeader(label: strings.settingsUsageSection),
            RlGroup(
              children: <Widget>[
                RlSwitchRow(
                  label: strings.settingsShareUsage,
                  subtitle: strings.settingsShareUsageDetail,
                  value: ref.watch(usageSharingProvider) ?? false,
                  onChanged: (bool enabled) => ref
                      .read(usageSharingProvider.notifier)
                      .set(enabled: enabled),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileVisibility extends ConsumerWidget {
  const _ProfileVisibility({required this.profile});

  final ApiProfile profile;

  Future<void> _makePublic(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    // Strangers can see it from the next moment on, so it is asked about.
    // Going private isn't.
    final bool? sure = await RlSheet.confirm(
      context: context,
      title: strings.settingsMakePublicTitle,
      message: strings.settingsMakePublicBody,
      confirmLabel: strings.settingsMakePublicConfirm,
      cancelLabel: strings.actionCancel,
    );
    if (sure != true || !context.mounted) return;
    await ref
        .read(profileVisibilityProvider.notifier)
        .set(ProfileVisibility.public);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ProfileVisibilityState change = ref.watch(profileVisibilityProvider);
    final bool public =
        (change.choosing ?? profile.visibility) == ProfileVisibility.public;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        RlSectionHeader(label: strings.settingsProfileVisibility),
        RlGroup(
          children: <Widget>[
            RlChoiceRow(
              label: strings.settingsProfilePrivate,
              subtitle: strings.settingsProfilePrivateDetail,
              selected: !public,
              onTap: () {
                if (!public) return;
                ref
                    .read(profileVisibilityProvider.notifier)
                    .set(ProfileVisibility.private);
              },
            ),
            RlChoiceRow(
              label: strings.settingsProfilePublic,
              subtitle: strings.settingsProfilePublicDetail,
              selected: public,
              onTap: () {
                if (!public) _makePublic(context, ref);
              },
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.lg,
          ),
          child: Text(
            strings.settingsProfileVisibilityNote,
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
        ),
        if (change.failure case final failure?) ...<Widget>[
          RlNotice(message: failure.describe(strings)),
          const SizedBox(height: AppSpacing.lg),
        ],
        RlGroup(
          children: <Widget>[
            RlListRow(
              label: strings.blockedTitle,
              onTap: () => Navigator.of(
                context,
              ).push(DriverListScreen.route(DriverListKind.blocked)),
            ),
          ],
        ),
      ],
    );
  }
}
