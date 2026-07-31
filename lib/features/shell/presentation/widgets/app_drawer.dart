import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/auth/auth_providers.dart';
import '../../../../services/auth/auth_user.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_logo.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../devices/presentation/devices_screen.dart';
import '../../../profile/presentation/profile_screen.dart';
import '../../../settings/presentation/settings_screen.dart';

/// The hamburger menu.
///
/// Holds the destinations that don't earn a tab: profile, leaderboard,
/// vehicle setup, settings, and the account actions.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    // A sheet, not an AlertDialog — see `widgets/rl_sheet.dart`.
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.authSignOutSheetTitle,
      message: strings.authSignOutSheetBody,
      confirmLabel: strings.authSignOutAction,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;

    // Close the drawer first; AuthGate replaces the tree once the auth stream
    // reports the sign-out.
    navigator.pop();
    await ref.read(authServiceProvider).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final AuthUser? user = ref.watch(currentUserProvider);

    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.82,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: AppSpacing.xl),
              RlWordmark(label: strings.appName, markSize: 28),
              const SizedBox(height: AppSpacing.sm),
              Text(
                user?.email == null
                    ? strings.appTagline
                    : strings.menuSignedInAs(user!.email!),
                style: context.typography.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.lg),
              Divider(color: palette.hairline),
              RlListRow(
                label: strings.menuProfile,
                icon: Icons.person_outline_rounded,
                onTap: () {
                  Navigator.of(context)
                    ..pop()
                    ..push(ProfileScreen.route());
                },
              ),
              RlListRow(
                label: strings.menuLeaderboard,
                icon: Icons.leaderboard_outlined,
                value: strings.comingSoonLabel,
              ),
              RlListRow(
                label: strings.menuDevices,
                icon: Icons.settings_input_component_outlined,
                onTap: () {
                  Navigator.of(context)
                    ..pop()
                    ..push(DevicesScreen.route());
                },
              ),
              RlListRow(
                label: strings.menuSettings,
                icon: Icons.tune_rounded,
                onTap: () {
                  Navigator.of(context)
                    ..pop()
                    ..push(SettingsScreen.route());
                },
              ),
              const Spacer(),
              Divider(color: palette.hairline),
              RlListRow(
                label: strings.authSignOutAction,
                icon: Icons.logout_rounded,
                tone: palette.danger,
                onTap: () => _confirmSignOut(context, ref),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }
}
