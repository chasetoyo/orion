import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/result/result.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../services/biometrics/biometric_credential_store.dart';
import '../../../services/biometrics/biometric_providers.dart';
import '../../../widgets/rl_activity_dots.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_switch_row.dart';
import '../../auth/application/biometric_sign_in_controller.dart';
import '../../auth/application/sign_out_controller.dart';
import 'widgets/biometric_password_sheet.dart';
import 'widgets/settings_list.dart';
import 'widgets/settings_outcome_sheet.dart';

/// Which of the three account actions is running.
///
/// One field rather than a flag apiece: they are mutually exclusive by nature —
/// two of them end the session — and a single value is what lets every row read
/// "something else is happening" without knowing what.
enum _AccountAction { changePassword, signOut, deleteAccount }

/// The identity behind the session: the address it belongs to, and the three
/// ways out of it.
///
/// Stateful for one reason: every row here fires a request that takes a
/// visible moment, and a row that looks idle while its request is in flight
/// invites the same press again. Change password did exactly that — each tap
/// sent another reset mail and stacked another sheet on top of the last.
class AccountSettingsScreen extends ConsumerStatefulWidget {
  const AccountSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const AccountSettingsScreen());

  @override
  ConsumerState<AccountSettingsScreen> createState() =>
      _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends ConsumerState<AccountSettingsScreen> {
  _AccountAction? _running;

  bool get _isBusy => _running != null;

  /// Firebase has no in-app password change — only a reset email to the
  /// address already on the account, which is all this needs since the
  /// email itself isn't editable here.
  Future<void> _changePassword() async {
    if (_isBusy) return;
    final AppStrings strings = context.strings;
    final String? email = ref.read(currentUserProvider)?.email;
    if (email == null) return;

    setState(() => _running = _AccountAction.changePassword);
    final VoidResult result = await ref
        .read(authServiceProvider)
        .sendPasswordReset(email: email);
    if (!mounted) return;
    // Cleared before the sheet, not after: the rows behind it are idle again
    // the moment the request is, and leaving them showing activity for as long
    // as someone reads the message would be a lie about what's running.
    setState(() => _running = null);

    await showSettingsOutcomeSheet(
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

  Future<void> _setBiometricSignIn(bool enabled, String label) async {
    if (_isBusy) return;
    if (enabled) {
      await showRlSheet<void>(
        context: context,
        builder: (_) => BiometricPasswordSheet(title: label),
      );
      return;
    }
    final AppStrings strings = context.strings;
    final VoidResult result = await ref
        .read(biometricSignInControllerProvider.notifier)
        .disable();
    if (!mounted) return;
    if (result case Err<void>(:final AppFailure failure)) {
      await showSettingsOutcomeSheet(
        context,
        title: strings.errorTitle,
        message: failure.describe(strings),
      );
    }
  }

  Future<void> _confirmDeleteAccount() async {
    if (_isBusy) return;
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.settingsDeleteAccountSheetTitle,
      message: strings.settingsDeleteAccountSheetBody,
      confirmLabel: strings.settingsDeleteAccountConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true || !mounted || _isBusy) return;

    setState(() => _running = _AccountAction.deleteAccount);
    // Read up front: a delete that works takes this screen down with it.
    final BiometricSignInController biometrics = ref.read(
      biometricSignInControllerProvider.notifier,
    );
    final bool savedHere =
        ref.read(biometricSignInControllerProvider) ==
        ref.read(currentUserProvider)?.id;
    final VoidResult result = await ref
        .read(authServiceProvider)
        .deleteAccount();
    if (result.isOk && savedHere) await biometrics.disable();
    // A success needs nothing here: deleting the account signs it out at
    // the provider, `authStateChanges` emits null, and AuthGate swaps the
    // tree and unwinds back to it — this screen never navigates itself.
    if (!mounted) return;
    setState(() => _running = null);

    if (result case Err<void>(:final AppFailure failure)) {
      await showSettingsOutcomeSheet(
        context,
        title: strings.errorTitle,
        message: failure.describe(strings),
      );
    }
  }

  Future<void> _confirmSignOut() async {
    if (_isBusy) return;
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.authSignOutSheetTitle,
      message: strings.authSignOutSheetBody,
      confirmLabel: strings.authSignOutAction,
      cancelLabel: strings.actionCancel,
    );
    if (confirmed != true || !mounted || _isBusy) return;

    setState(() => _running = _AccountAction.signOut);
    // Clearing the account's data outlives this screen — AuthGate pops back to
    // itself the moment the session ends — so the controller, not the widget,
    // owns the rest of it.
    final VoidResult result = await ref
        .read(signOutControllerProvider.notifier)
        .signOut();
    if (!mounted) return;
    setState(() => _running = null);

    if (result case Err<void>(:final AppFailure failure)) {
      await showSettingsOutcomeSheet(
        context,
        title: strings.errorTitle,
        message: failure.describe(strings),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final AuthUser? user = ref.watch(currentUserProvider);
    final BiometricKind? biometricKind = ref
        .watch(biometricKindProvider)
        .valueOrNull;
    final String? biometricLabel = biometricKind == null
        ? null
        : strings.authBiometricSignInAction(biometricKind.label(strings));
    final String? biometricUserId = ref.watch(
      biometricSignInControllerProvider,
    );

    return RlScaffold(
      appBar: RlAppBar(title: strings.settingsAccount, showBackButton: true),
      body: SettingsList(
        footer: RlGroup(
          children: <Widget>[
            _ActionRow(
              label: strings.authSignOutAction,
              icon: Icons.logout_rounded,
              action: _AccountAction.signOut,
              running: _running,
              onTap: _confirmSignOut,
            ),
            _ActionRow(
              label: strings.settingsDeleteAccount,
              icon: Icons.delete_outline_rounded,
              tone: palette.danger,
              action: _AccountAction.deleteAccount,
              running: _running,
              onTap: _confirmDeleteAccount,
            ),
          ],
        ),
        children: <Widget>[
          RlListRow(
            label: strings.settingsAccountEmailLabel,
            icon: Icons.email_outlined,
            readOnly: true,
            // Under the label, where it can use the full row and wrap; as a
            // trailing value it was capped and cut off.
            subtitle: user?.email ?? strings.profileNotSetLabel,
          ),
          _ActionRow(
            label: strings.settingsChangePassword,
            icon: Icons.lock_reset_rounded,
            action: _AccountAction.changePassword,
            running: _running,
            onTap: _changePassword,
          ),
          if (biometricLabel != null)
            RlSwitchRow(
              label: biometricLabel,
              icon: biometricKind == BiometricKind.faceId
                  ? Icons.face_rounded
                  : Icons.fingerprint_rounded,
              value: user != null && biometricUserId == user.id,
              onChanged: (bool enabled) =>
                  _setBiometricSignIn(enabled, biometricLabel),
            ),
        ],
      ),
    );
  }
}

/// A row that can be waiting on its own request.
///
/// The row that was tapped shows activity; the others simply stop responding,
/// because two of these three actions end the session and none of them should
/// be racing another.
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.label,
    required this.icon,
    required this.action,
    required this.running,
    required this.onTap,
    this.tone,
  });

  final String label;
  final IconData icon;
  final _AccountAction action;
  final _AccountAction? running;
  final VoidCallback onTap;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final bool isRunning = running == action;

    return RlListRow(
      label: label,
      icon: icon,
      tone: tone,
      trailing: isRunning ? const RlActivityDots() : null,
      onTap: running == null ? onTap : null,
    );
  }
}
