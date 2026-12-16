import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_avatar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../history/presentation/history_screen.dart';
import '../../settings/application/units_controller.dart';
import '../application/gender.dart';
import '../application/profile_providers.dart';
import 'profile_editor_screen.dart';

/// Driver profile.
///
/// Three states, decided by `GET /api/v1/profiles/{user_id}`: still loading,
/// no profile yet (a 404, which is the normal state of a new account), or a
/// profile to show.
///
/// Reached from the drawer rather than a tab — it doesn't have its own
/// [RlScaffold], so [route] supplies one; nothing about the widget itself
/// assumes a back button.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(
      builder: (BuildContext context) => RlScaffold(
        appBar: RlAppBar(
          title: context.strings.profileTitle,
          showBackButton: true,
        ),
        body: const ProfileScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiProfile?> profile = ref.watch(profileProvider);

    return profile.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (Object error, StackTrace _) => _ProfileError(error: error),
      data: (ApiProfile? value) => value == null
          ? _NoProfileYet(strings: strings)
          : _ProfileDetail(profile: value),
    );
  }
}

/// A brand-new account: the 404 turned into an invitation.
class _NoProfileYet extends StatelessWidget {
  const _NoProfileYet({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return RlEmptyState(
      icon: Icons.person_outline_rounded,
      title: strings.profileEmptyTitle,
      message: strings.profileEmptyBody,
      actionLabel: strings.profileEmptyAction,
      onAction: () => Navigator.of(context).push(ProfileEditorScreen.route()),
    );
  }
}

class _ProfileError extends ConsumerWidget {
  const _ProfileError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            RlNotice(
              message: switch (error) {
                final AppFailure failure => failure.describe(strings),
                _ => strings.errorUnknown,
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            RlButton(
              label: strings.actionRetry,
              variant: RlButtonVariant.secondary,
              expand: false,
              size: RlButtonSize.compact,
              onPressed: () => ref.invalidate(profileProvider),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileDetail extends ConsumerStatefulWidget {
  const _ProfileDetail({required this.profile});

  final ApiProfile profile;

  @override
  ConsumerState<_ProfileDetail> createState() => _ProfileDetailState();
}

class _ProfileDetailState extends ConsumerState<_ProfileDetail> {
  /// Whether the last pull-to-refresh reached the backend.
  ///
  /// Local to the screen rather than provider state: the profile on show is
  /// still the right answer, so this is a note about the *gesture* the driver
  /// just made and belongs to the screen they made it on. A refresh that
  /// succeeds clears it; leaving the screen forgets it.
  ///
  /// A flag and not the failure, because the copy does not vary — see the
  /// notice below.
  bool _refreshFailed = false;

  Future<void> _refresh() async {
    final AppFailure? failure = await ref
        .read(profileProvider.notifier)
        .refresh();
    if (!mounted) return;
    setState(() => _refreshFailed = failure != null);
  }

  @override
  Widget build(BuildContext context) {
    final ApiProfile profile = widget.profile;
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final UnitSystem units = ref.watch(unitsProvider);
    final AuthUser? user = ref.watch(currentUserProvider);
    final String? localPhoto = ref.watch(localProfilePhotoProvider).valueOrNull;

    final Height? height = profile.heightCm == null
        ? null
        : Height.fromCentimetres(profile.heightCm!);
    final Weight? weight = profile.weightKg == null
        ? null
        : Weight.fromKilograms(profile.weightKg!);
    final Gender? gender = Gender.fromApi(profile.gender);

    // Every row on this screen leads to the same place — the editor opens on
    // the whole profile, not on one field — so the taps are all this one call.
    void edit() => Navigator.of(context).push(ProfileEditorScreen.route());

    return RefreshIndicator(
      color: palette.accent,
      backgroundColor: palette.surface,
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.lg,
        ),
        children: <Widget>[
          // Word for word what a failed sync says on the Tracks and Sessions
          // tabs, and deliberately not the failure's own message: a pull that
          // doesn't land is one thing to a driver, and telling them the
          // request timed out here and that there is no connection there
          // makes one problem read as two. There is nothing about the cache
          // either — the profile below is still the profile.
          if (_refreshFailed) ...<Widget>[
            RlNotice(message: strings.errorNetwork),
            const SizedBox(height: AppSpacing.lg),
          ],
          _IdentityCard(
            profile: profile,
            email: user?.email,
            localPhotoPath: localPhoto,
            onTap: edit,
          ),

          RlSectionHeader(label: strings.profileMeasurementsSection),
          RlGroup(
            children: <Widget>[
              RlListRow(
                label: strings.profileGenderLabel,
                value: gender?.label(strings) ?? strings.profileNotSetLabel,
                onTap: edit,
              ),
              RlListRow(
                label: strings.profileHeightLabel,
                value:
                    height?.label(units, strings) ?? strings.profileNotSetLabel,
                onTap: edit,
              ),
              RlListRow(
                label: strings.profileWeightLabel,
                value:
                    weight?.label(units, strings) ?? strings.profileNotSetLabel,
                onTap: edit,
              ),
              RlListRow(
                label: strings.profileBirthdayLabel,
                value: profile.birthday == null
                    ? strings.profileNotSetLabel
                    : DateFormatting.mediumDate(
                        profile.birthday!,
                        strings.localeName,
                      ),
                onTap: edit,
              ),
            ],
          ),
          RlSectionHeader(label: strings.profileDrivingSection),
          RlGroup(
            children: <Widget>[
              RlListRow(
                label: strings.menuHistory,
                onTap: () => Navigator.of(context).push(HistoryScreen.route()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Photo, name, username, email.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.profile,
    required this.email,
    required this.localPhotoPath,
    required this.onTap,
  });

  final ApiProfile profile;
  final String? email;
  final String? localPhotoPath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      highlightRadius: AppRadii.lg,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
          border: Border.all(color: palette.hairline),
        ),
        child: Row(
          children: <Widget>[
            RlAvatar(
              diameter: 68,
              localPath: localPhotoPath,
              imageUrl: profile.profilePhotoUrl,
              fallbackLabel: profile.displayName,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    profile.displayName,
                    style: context.typography.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '@${profile.username}',
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.accent,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (email != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      email!,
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
