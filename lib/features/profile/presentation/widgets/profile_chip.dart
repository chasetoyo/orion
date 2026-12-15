import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_profile.dart';
import '../../../../services/auth/auth_providers.dart';
import '../../../../widgets/rl_avatar.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_skeleton.dart';
import '../../application/profile_providers.dart';
import '../profile_screen.dart';

/// Who the app is recording for, as a card that leads to the full profile.
///
/// It sits at the top of Settings, above the rows, because a phone on a track
/// day gets handed between drivers sharing a car: which driver the next session
/// will be filed under is the first question the page has to answer, and the
/// way to change it should not be filed under a row like a preference.
///
/// The profile arrives over the network, so there are three states and they are
/// kept distinct on purpose:
///
/// * **Still loading** — placeholders. A stand-in that looks like a value is
///   worse than one that obviously isn't: rendering the fallback here would
///   show a driver "Your profile" and their email for a beat and then swap both
///   for their real name.
/// * **No profile on the account** — a resolved 404, the normal state of a new
///   sign-up. The fallback is then the correct answer rather than a guess.
/// * **Loaded** — name, username and photo.
class ProfileChip extends ConsumerWidget {
  const ProfileChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    final AsyncValue<ApiProfile?> profileAsync = ref.watch(profileProvider);
    final ApiProfile? profile = profileAsync.valueOrNull;
    final String? photoPath = ref.watch(localProfilePhotoProvider).valueOrNull;
    final String? email = ref.watch(currentUserProvider)?.email;
    final bool unknown = profileAsync.isLoading && !profileAsync.hasValue;

    return RlPressable(
      onPressed: () => Navigator.of(context).push(ProfileScreen.route()),
      scale: 0.99,
      highlightRadius: AppRadii.lg,
      semanticLabel: strings.menuProfile,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
          border: Border.all(color: palette.hairline),
        ),
        child: Row(
          children: <Widget>[
            if (unknown)
              const RlSkeleton.circle(diameter: 52)
            else
              RlAvatar(
                diameter: 52,
                localPath: photoPath,
                imageUrl: profile?.profilePhotoUrl,
                fallbackLabel: profile?.displayName ?? email,
              ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: unknown
                    // Bars roughly the length of the name and username they
                    // stand in for, so the card does not resize when the real
                    // thing lands.
                    ? const <Widget>[
                        RlSkeleton(width: 132, height: 15),
                        SizedBox(height: AppSpacing.xs),
                        RlSkeleton(width: 84, height: 12),
                      ]
                    : <Widget>[
                        Text(
                          profile?.displayName ?? strings.menuSignedOutName,
                          style: context.typography.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // The username is what other drivers see on a
                        // leaderboard, so it is worth a line. Without one, the
                        // email at least says which account this is.
                        if (profile != null)
                          Text(
                            '@${profile.username}',
                            style: context.typography.bodySmall?.copyWith(
                              color: palette.accent,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          )
                        else if (email != null)
                          Text(
                            email,
                            style: context.typography.bodySmall?.copyWith(
                              color: palette.inkMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: palette.inkFaint,
            ),
          ],
        ),
      ),
    );
  }
}
