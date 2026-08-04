import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/legal_links.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/app_info/app_info_providers.dart';
import '../../../services/app_info/app_info_service.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/links/link_providers.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../obd/presentation/obd_channels_screen.dart';
import '../application/units_controller.dart';

/// Settings.
///
/// Every choice here opens a bottom sheet — the app has no dialogs.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen());

  Future<void> _pickThemeMode(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final ThemeMode current = ref.read(themeModeProvider);

    final ThemeMode? picked = await showRlSheet<ThemeMode>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: strings.settingsAppearance,
        children: <Widget>[
          for (final ThemeMode mode in ThemeMode.values)
            _ChoiceRow(
              label: _themeModeLabel(mode, strings),
              selected: mode == current,
              onTap: () => Navigator.of(sheetContext).pop(mode),
            ),
        ],
      ),
    );
    if (picked != null) {
      await ref.read(themeModeProvider.notifier).set(picked);
    }
  }

  Future<void> _pickUnits(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final UnitSystem current = ref.read(unitsProvider);

    final UnitSystem? picked = await showRlSheet<UnitSystem>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: strings.settingsUnits,
        children: <Widget>[
          for (final UnitSystem units in UnitSystem.values)
            _ChoiceRow(
              label: units.label(strings),
              selected: units == current,
              onTap: () => Navigator.of(sheetContext).pop(units),
            ),
        ],
      ),
    );
    if (picked != null) {
      await ref.read(unitsProvider.notifier).set(picked);
    }
  }

  /// Firebase has no in-app password change — only a reset email to the
  /// address already on the account, which is all this needs since the
  /// email itself isn't editable here.
  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final String? email = ref.read(currentUserProvider)?.email;
    if (email == null) return;

    final VoidResult result = await ref
        .read(authServiceProvider)
        .sendPasswordReset(email: email);
    if (!context.mounted) return;

    await _showOutcomeSheet(
      context,
      title: result.isOk
          ? strings.settingsChangePasswordSentTitle
          : strings.errorTitle,
      message: result.fold(
        (_) => strings.settingsChangePasswordSentBody(email),
        (AppFailure failure) => failure.describe(strings),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.settingsDeleteAccountSheetTitle,
      message: strings.settingsDeleteAccountSheetBody,
      confirmLabel: strings.settingsDeleteAccountConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;

    final VoidResult result = await ref
        .read(authServiceProvider)
        .deleteAccount();
    // A success needs nothing here: deleting the account signs it out at
    // the provider, `authStateChanges` emits null, and AuthGate swaps the
    // tree on its own — this screen never navigates itself.
    if (result case Err<void>(:final AppFailure failure)) {
      if (!context.mounted) return;
      await _showOutcomeSheet(
        context,
        title: strings.errorTitle,
        message: failure.describe(strings),
      );
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.authSignOutSheetTitle,
      message: strings.authSignOutSheetBody,
      confirmLabel: strings.authSignOutAction,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;
    await ref.read(authServiceProvider).signOut();
  }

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
      await _showOutcomeSheet(
        context,
        title: strings.errorTitle,
        message: strings.settingsAboutLinkFailed,
      );
    }
  }

  /// A single message with a single way out — the shape every async action
  /// on this screen reports its outcome through.
  Future<void> _showOutcomeSheet(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    final AppStrings strings = context.strings;
    return showRlSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: title,
        message: message,
        children: <Widget>[
          RlButton(
            label: strings.actionDone,
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
        ],
      ),
    );
  }

  static String _themeModeLabel(ThemeMode mode, AppStrings strings) {
    return switch (mode) {
      ThemeMode.system => strings.settingsThemeSystem,
      ThemeMode.light => strings.settingsThemeLight,
      ThemeMode.dark => strings.settingsThemeDark,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final UnitSystem units = ref.watch(unitsProvider);
    final AuthUser? user = ref.watch(currentUserProvider);
    final AsyncValue<AppInfo> appInfo = ref.watch(appInfoProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsTitle, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.sm,
          ),
          children: <Widget>[
            RlSectionHeader(label: strings.settingsAppearance),
            RlListRow(
              label: strings.settingsAppearance,
              icon: Icons.contrast_rounded,
              value: _themeModeLabel(themeMode, strings),
              onTap: () => _pickThemeMode(context, ref),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.settingsUnits,
              icon: Icons.speed_rounded,
              value: units.label(strings),
              onTap: () => _pickUnits(context, ref),
            ),

            RlSectionHeader(label: strings.settingsRecording),
            RlListRow(
              label: strings.obdChannelsTitle,
              icon: Icons.data_object_rounded,
              // A second way in, because the adapter's card is the other one
              // and a driver cannot review their channels before they own one.
              onTap: () =>
                  Navigator.of(context).push(ObdChannelsScreen.route()),
            ),

            RlSectionHeader(label: strings.settingsAccount),
            RlListRow(
              label: strings.settingsAccountEmailLabel,
              icon: Icons.email_outlined,
              value: user?.email ?? strings.profileNotSetLabel,
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.settingsChangePassword,
              icon: Icons.lock_reset_rounded,
              onTap: () => _changePassword(context, ref),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.authSignOutAction,
              icon: Icons.logout_rounded,
              tone: palette.danger,
              onTap: () => _confirmSignOut(context, ref),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.settingsDeleteAccount,
              icon: Icons.delete_outline_rounded,
              tone: palette.danger,
              onTap: () => _confirmDeleteAccount(context, ref),
            ),

            RlSectionHeader(label: strings.settingsAbout),
            _LinkRow(
              label: strings.settingsAboutLegalNotice,
              icon: Icons.description_outlined,
              onTap: () => _openLink(context, ref, LegalLinks.legalNotice),
            ),
            Divider(color: palette.hairline),
            _LinkRow(
              label: strings.settingsAboutTermsOfService,
              icon: Icons.gavel_rounded,
              onTap: () => _openLink(context, ref, LegalLinks.termsOfService),
            ),
            Divider(color: palette.hairline),
            _LinkRow(
              label: strings.settingsAboutPrivacyPolicy,
              icon: Icons.privacy_tip_outlined,
              onTap: () => _openLink(context, ref, LegalLinks.privacyPolicy),
            ),
            Divider(color: palette.hairline),
            _LinkRow(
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

/// A selectable row inside a picker sheet.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlListRow(
      label: label,
      onTap: onTap,
      tone: selected ? palette.accent : null,
      trailing: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        size: 20,
        color: selected ? palette.accent : palette.inkFaint,
      ),
    );
  }
}

/// A row that leaves the app rather than navigating within it.
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlListRow(
      label: label,
      icon: icon,
      onTap: onTap,
      trailing: Icon(
        Icons.open_in_new_rounded,
        size: 16,
        color: palette.inkFaint,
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
