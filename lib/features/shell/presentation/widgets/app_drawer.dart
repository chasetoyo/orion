import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_profile.dart';
import '../../../../services/auth/auth_providers.dart';
import '../../../../services/auth/auth_user.dart';
import '../../../../widgets/rl_avatar.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../../../widgets/rl_skeleton.dart';
import '../../../auth/application/sign_out_controller.dart';
import '../../../devices/presentation/devices_screen.dart';
import '../../../profile/application/profile_providers.dart';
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
    // reports the sign-out. The controller then clears what belonged to the
    // account — it outlives this drawer, which is gone by the time it finishes.
    navigator.pop();
    await ref.read(signOutControllerProvider.notifier).signOut();
  }

  /// Closes the drawer, then opens [route] over the tab the driver came from.
  static void _open(BuildContext context, Route<void> route) {
    Navigator.of(context)
      ..pop()
      ..push(route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final AuthUser? user = ref.watch(currentUserProvider);

    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.86,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(
          right: Radius.circular(AppRadii.xl + 8),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: AppSpacing.lg),
              _DrawerIdentity(fallbackEmail: user?.email),
              const SizedBox(height: AppSpacing.lg),
              _MenuCard(
                children: <Widget>[
                  RlListRow(
                    label: strings.menuProfile,
                    glyph: RlGlyphs.person,
                    onTap: () => _open(context, ProfileScreen.route()),
                  ),
                  RlListRow(
                    label: strings.menuDevices,
                    glyph: RlGlyphs.phone,
                    onTap: () => _open(context, DevicesScreen.route()),
                  ),
                  RlListRow(
                    label: strings.menuLeaderboard,
                    glyph: RlGlyphs.trophy,
                    value: strings.comingSoonLabel,
                    showChevron: false,
                  ),
                  RlListRow(
                    label: strings.menuSettings,
                    glyph: RlGlyphs.sliders,
                    onTap: () => _open(context, SettingsScreen.route()),
                  ),
                ],
              ),
              const Spacer(),
              _MenuCard(
                children: <Widget>[
                  RlListRow(
                    label: strings.authSignOutAction,
                    glyph: RlGlyphs.signOut,
                    tone: palette.destructive,
                    showChevron: false,
                    onTap: () => _confirmSignOut(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}

/// Groups the drawer's rows on the panel's own surface, with no tint behind
/// them.
class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return RlGroup(color: context.palette.surface, children: children);
  }
}

/// Who is signed in, at the top of the drawer.
///
/// The photo and the driver's name, with the account's email beneath, and the
/// whole block leads to the profile.
///
/// The profile arrives over the network, so there are three states and they
/// are kept distinct on purpose:
///
/// * **Still loading**: placeholders. A stand-in that looks like a value,
///   such as the email, would be replaced by the real name a moment later.
/// * **No profile on the account**: a resolved 404, the normal state of a new
///   sign-up. The fallback is then the correct answer, not a guess.
/// * **Loaded**: name and photo.
class _DrawerIdentity extends ConsumerWidget {
  const _DrawerIdentity({required this.fallbackEmail});

  final String? fallbackEmail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiProfile?> profileAsync = ref.watch(profileProvider);
    final ApiProfile? profile = profileAsync.valueOrNull;
    final String? photoPath = ref.watch(localProfilePhotoProvider).valueOrNull;
    final String? name = profile?.displayName;

    // Still fetching, and nothing known yet. Not the same as a resolved 404.
    final bool unknown = profileAsync.isLoading && !profileAsync.hasValue;

    return RlPressable(
      onPressed: () => AppDrawer._open(context, ProfileScreen.route()),
      scale: 0.99,
      child: Padding(
        // Vertical only, so the avatar stays flush with the icons in the rows
        // below it and the block still reads as part of the same column.
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            if (unknown)
              const RlSkeleton.circle(diameter: 56)
            else
              RlAvatar(
                diameter: 56,
                localPath: photoPath,
                imageUrl: profile?.profilePhotoUrl,
                fallbackLabel: name ?? fallbackEmail,
              ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: unknown
                    // Bars roughly the length of the name they stand in for, so
                    // the header does not resize when the real thing lands.
                    ? const <Widget>[RlSkeleton(width: 132, height: 15)]
                    : <Widget>[
                        Text(
                          name ?? strings.menuSignedOutName,
                          style: context.typography.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (fallbackEmail != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            strings.menuSignedInAs(fallbackEmail!),
                            style: context.typography.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
