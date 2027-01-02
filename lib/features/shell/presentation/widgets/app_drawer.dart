import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_profile.dart';
import '../../../../services/app_info/app_info_providers.dart';
import '../../../../services/app_info/app_info_service.dart';
import '../../../../widgets/rl_avatar.dart';
import '../../../../widgets/rl_count_badge.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_logo.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_skeleton.dart';
import '../../../auth/application/sign_out_controller.dart';
import '../../../auth/presentation/sign_out_sheet.dart';
import '../../../profile/application/profile_providers.dart';
import '../../../profile/presentation/profile_screen.dart';
import '../../../settings/presentation/devices_settings_screen.dart';
import '../../../settings/presentation/settings_screen.dart';
import '../../../sharing/application/social_counts.dart';
import '../../../sharing/presentation/shared_feed_screen.dart';

/// The hamburger menu.
///
/// Holds the destinations that don't earn a tab: profile, devices, settings,
/// and the account actions. GPS and OBD-II live under Devices.
///
/// Everything in it starts on one left edge: the photo, the icons, the dividers
/// and the mark. The margin there is the same as on the right.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  static const double _photoDiameter = 48;

  /// The column the icons and the mark sit at the left of, so every label
  /// starts in the same place.
  static const double _leadingWidth = 24;

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final NavigatorState navigator = Navigator.of(context);

    // A sheet, not an AlertDialog — see `widgets/rl_sheet.dart`.
    final bool confirmed = await confirmSignOut(
      context,
      ref,
      isDestructive: true,
    );
    if (!confirmed) return;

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
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: AppSpacing.lg),
              const _DrawerIdentity(),
              const SizedBox(height: AppSpacing.lg),
              _MenuRow(
                label: strings.menuProfile,
                glyph: RlGlyphs.person,
                count: ref.watch(waitingRequestsProvider),
                onTap: () => _open(context, ProfileScreen.route()),
              ),
              const _MenuDivider(),
              _MenuRow(
                label: strings.menuShared,
                glyph: RlGlyphs.route,
                onTap: () => _open(context, SharedFeedScreen.route()),
              ),
              const _MenuDivider(),
              _MenuRow(
                label: strings.menuDevices,
                glyph: RlGlyphs.bluetooth,
                onTap: () => _open(context, DevicesSettingsScreen.route()),
              ),
              const _MenuDivider(),
              _MenuRow(
                label: strings.menuSettings,
                glyph: RlGlyphs.sliders,
                onTap: () => _open(context, SettingsScreen.route()),
              ),
              const Spacer(),
              _MenuRow(
                label: strings.authSignOutAction,
                glyph: RlGlyphs.signOut,
                tone: palette.destructive,
                showChevron: false,
                onTap: () => _confirmSignOut(context, ref),
              ),
              const _MenuDivider(),
              const _DrawerBuild(),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}

/// A destination or action, with its icon on the drawer's left edge.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.label,
    required this.glyph,
    required this.onTap,
    this.tone,
    this.showChevron = true,
    this.count = 0,
  });

  final String label;
  final RlGlyphs glyph;
  final VoidCallback onTap;
  final Color? tone;
  final bool showChevron;

  /// How many things behind the row are waiting for an answer.
  final int count;

  @override
  Widget build(BuildContext context) {
    return RlListRow(
      label: label,
      leading: SizedBox(
        width: AppDrawer._leadingWidth,
        child: Align(
          alignment: Alignment.centerLeft,
          child: RlGlyph(glyph, color: tone ?? context.palette.inkMuted),
        ),
      ),
      tone: tone,
      showChevron: showChevron,
      trailing: count == 0 ? null : RlCountBadge(count: count),
      onTap: onTap,
    );
  }
}

/// The hairline between rows, from one margin to the other.
class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: context.palette.hairline);
  }
}

/// The mark, the name and the installed version, at the foot of the drawer.
class _DrawerBuild extends ConsumerWidget {
  const _DrawerBuild();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppInfo? info = ref.watch(appInfoProvider).valueOrNull;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: <Widget>[
          const RlLogoMark(size: AppDrawer._leadingWidth),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(strings.appName, style: context.typography.titleMedium),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  // A blank line until the version is read, so the rows above
                  // don't move when it arrives.
                  info == null
                      ? ''
                      : strings.settingsAboutVersionLabel(
                          info.version,
                          info.buildNumber,
                        ),
                  style: context.typography.bodySmall?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Who is signed in, at the top of the drawer.
///
/// The photo and the driver's name, not their email address. An email is an
/// account credential, not an identity, so it stays out of the menu. The whole
/// block leads to the profile.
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
  const _DrawerIdentity();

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
        // Vertical only: the photo sits on the drawer's left edge.
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            if (unknown)
              const RlSkeleton.circle(diameter: AppDrawer._photoDiameter)
            else
              RlAvatar(
                diameter: AppDrawer._photoDiameter,
                path: photoPath,
                fallbackLabel: ref.watch(avatarLabelProvider),
              ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: unknown
                  // A bar roughly the length of the name it stands in for.
                  ? const Align(
                      alignment: Alignment.centerLeft,
                      child: RlSkeleton(width: 132, height: 15),
                    )
                  : Text(
                      name ?? strings.menuSignedOutName,
                      style: context.typography.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
