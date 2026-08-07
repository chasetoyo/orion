import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import 'widgets/settings_outcome_sheet.dart';

/// The identity behind the session: the address it belongs to, and the three
/// ways out of it.
class AccountSettingsScreen extends ConsumerWidget {
  const AccountSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const AccountSettingsScreen());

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

    await showSettingsOutcomeSheet(
      context,
      title: result.isOk
          ? strings.settingsChangePasswordSentTitle
          : strings.errorTitle,
      icon: Icons.mail_outlined,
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
      icon: Icons.person_off_outlined,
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
      await showSettingsOutcomeSheet(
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
      icon: Icons.logout_outlined,
    );
    if (confirmed != true) return;
    await ref.read(authServiceProvider).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final AuthUser? user = ref.watch(currentUserProvider);

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsAccount, showBackButton: true),
      body: RlPageWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
            vertical: AppSpacing.sm,
          ),
          children: <Widget>[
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
              onTap: () => _confirmSignOut(context, ref),
            ),
            Divider(color: palette.hairline),
            RlListRow(
              label: strings.settingsDeleteAccount,
              icon: Icons.delete_outline_rounded,
              tone: palette.danger,
              onTap: () => _confirmDeleteAccount(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}
