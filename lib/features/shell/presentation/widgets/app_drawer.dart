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
import '../../../history/presentation/history_screen.dart';
import '../../../profile/application/profile_providers.dart';
import '../../../profile/presentation/profile_screen.dart';
import '../../../settings/presentation/settings_screen.dart';

/// The hamburger menu.
///
/// Holds the destinations that don't earn a tab: profile, leaderboard,
/// vehicle setup, settings, and the account actions.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  /// Shared by the identity block and the Profile row — tapping who you are is
  /// the same destination as tapping the word for it.
  void _openProfile(BuildContext context) {
    Navigator.of(context)
      ..pop()
      ..push(ProfileScreen.route());
  }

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
              _DrawerIdentity(
                fallbackEmail: user?.email,
                onTap: () => _openProfile(context),
              ),
              const SizedBox(height: AppSpacing.lg),
              _MenuCard(
                children: <Widget>[
                  RlListRow(
                    label: strings.menuProfile,
                    glyph: RlGlyphs.person,
                    onTap: () => _openProfile(context),
                  ),
                  RlListRow(
                    label: strings.menuDevices,
                    glyph: RlGlyphs.phone,
                    onTap: () {
                      Navigator.of(context)
                        ..pop()
                        ..push(DevicesScreen.route());
                    },
                  ),
                  RlListRow(
                    label: strings.menuHistory,
                    glyph: RlGlyphs.trophy,
                    onTap: () {
                      Navigator.of(context)
                        ..pop()
                        ..push(HistoryScreen.route());
                    },
                  ),
                  RlListRow(
                    label: strings.menuSettings,
                    glyph: RlGlyphs.sliders,
                    onTap: () {
                      Navigator.of(context)
                        ..pop()
                        ..push(SettingsScreen.route());
                    },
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

/// A group on the drawer's own surface, so it steps up to the raised tone
/// rather than disappearing into the panel.
class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return RlGroup(
      color: context.palette.canvas.withValues(alpha: 0.45),
      children: children,
    );
  }
}

/// Who is signed in, at the top of the drawer.
///
/// The photo and the driver's name, not their email address. An email is an
/// account credential, not an identity — it is the least recognisable thing we
/// hold about someone, and putting it here made the menu read like a settings
/// page rather than the driver's own.
///
/// The profile arrives over the network, so there are three states and they
/// are kept distinct on purpose:
///
/// * **Still loading** — placeholders. It used to render the fallback here,
///   which meant a driver saw "Your profile" and their email address for a
///   beat and then watched both get replaced by their real name. A stand-in
///   that looks like a value is worse than one that obviously isn't.
/// * **No profile on the account** — a resolved 404, which is the normal state
///   of a new sign-up. The fallback is then the correct answer, not a guess.
/// * **Loaded** — name, username and photo.
class _DrawerIdentity extends ConsumerWidget {
  const _DrawerIdentity({required this.fallbackEmail, required this.onTap});

  final String? fallbackEmail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiProfile?> profileAsync = ref.watch(profileProvider);
    final ApiProfile? profile = profileAsync.valueOrNull;
    final String? photoPath = ref.watch(localProfilePhotoProvider).valueOrNull;
    final String? name = profile?.displayName;

    // Still fetching, and nothing known yet. Not the same as a resolved 404 —
    // that means the account really has no profile, and the fallback below is
    // then the right answer rather than a stand-in.
    final bool unknown = profileAsync.isLoading && !profileAsync.hasValue;

    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      highlight: context.palette.ink.withValues(alpha: 0.05),
      semanticLabel: strings.menuProfile,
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
                    // Bars roughly the length of the name and username they
                    // stand in for, so the header does not resize when the
                    // real thing lands.
                    ? const <Widget>[
                        RlSkeleton(width: 132, height: 15),
                        SizedBox(height: AppSpacing.xs),
                        RlSkeleton(width: 84, height: 12),
                      ]
                    : <Widget>[
                        Text(
                          name ?? strings.menuSignedOutName,
                          style: context.typography.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // The username is what other drivers will see on a
                        // leaderboard, so it is worth a line. Without one, the
                        // email at least says which account this is.
                        if (fallbackEmail != null)
                          Text(
                            strings.menuSignedInAs(fallbackEmail!),
                            style: context.typography.bodySmall?.copyWith(
                              color: context.palette.inkMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
