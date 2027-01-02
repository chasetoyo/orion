import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_driver.dart';
import '../../../services/api/models/api_driver_stats.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_avatar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_count_badge.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_skeleton.dart';
import '../../sessions/application/session_sync_controller.dart';
import '../../settings/presentation/privacy_settings_screen.dart';
import '../../sharing/application/driver_lists.dart';
import '../../sharing/application/social_counts.dart';
import '../../sharing/presentation/driver_list_screen.dart';
import '../../sharing/presentation/find_drivers_screen.dart';
import '../../sharing/presentation/widgets/social_figures.dart';
import '../../tracks/application/track_config_names.dart';
import '../application/driver_history.dart';
import '../application/driver_stats_controller.dart';
import '../application/profile_providers.dart';
import 'profile_editor_screen.dart';
import 'widgets/all_time_totals.dart';
import 'widgets/best_score_card.dart';
import 'widgets/driven_tracks_strip.dart';

/// Driver profile.
///
/// Three states, decided by `GET /api/v1/profiles/{user_id}`: still loading,
/// no profile yet (a 404, which is the normal state of a new account), or a
/// profile to show.
///
/// Every figure opens what it was worked out from: a session, the list of
/// scores, the tracks, or the totals split by track.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'profile'),
    builder: (BuildContext context) => const ProfileScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiProfile?> profile = ref.watch(profileProvider);

    return RlScaffold(
      appBar: RlAppBar(
        title: strings.profileTitle,
        showBackButton: true,
        actions: <Widget>[
          // Only with something to edit. Without a profile the empty state's
          // own button is the way in.
          if (profile.valueOrNull != null)
            RlAppBarTextAction(
              label: strings.profileEditAction,
              onPressed: () =>
                  Navigator.of(context).push(ProfileEditorScreen.route()),
            ),
        ],
      ),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => _ProfileError(error: error),
        data: (ApiProfile? value) => value == null
            ? _NoProfileYet(strings: strings)
            : _ProfileDetail(profile: value),
      ),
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
    // A failed user lookup is held one level down, so ask both again.
    return RlFailureState(
      error: error,
      onRetry: () {
        ref
          ..invalidate(backendUserProvider)
          ..invalidate(profileProvider);
        return ref.read(profileProvider.future);
      },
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
  AppFailure? _refreshFailure;

  Future<void> _refresh() async {
    if (!ref
        .read(profileRefreshThrottleProvider)
        .admit(DateTime.now(), lastFailed: _refreshFailure != null)) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return;
    }
    final List<AppFailure?> results = await Future.wait(<Future<AppFailure?>>[
      ref.read(profileProvider.notifier).refresh(),
      ref.read(driverStatsProvider.notifier).refresh(),
      ref.read(socialCountsProvider.notifier).refresh().then((_) => null),
      ref
          .read(sessionSyncControllerProvider.notifier)
          .refreshManually()
          .then((_) => null),
    ]);
    if (!mounted) return;
    // A photo that couldn't be downloaded earlier gets another try.
    if (ref.read(localProfilePhotoProvider).hasError) {
      ref.invalidate(localProfilePhotoProvider);
    }
    // The profile's answer speaks for the pull. Totals that couldn't be
    // fetched say so in their own place, when there are none to show.
    setState(() => _refreshFailure = results.first);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final DriverHistory? history = ref.watch(driverHistoryProvider);

    return RefreshIndicator(
      color: palette.accent,
      backgroundColor: palette.surface,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          top: AppSpacing.lg,
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Word for word what a failed sync says on the Tracks and
                // Sessions tabs, and deliberately not the failure's own
                // message: a pull that doesn't land is one thing to a driver,
                // and telling them the request timed out here and that there
                // is no connection there makes one problem read as two. There
                // is nothing about the cache either — the profile below is
                // still the profile.
                if (_refreshFailure case final AppFailure failure) ...<Widget>[
                  RlNotice(message: failure.describe(strings)),
                  const SizedBox(height: AppSpacing.lg),
                ],
                _Identity(
                  profile: widget.profile,
                  localPhotoPath: ref
                      .watch(localProfilePhotoProvider)
                      .valueOrNull,
                  history: history,
                ),
                const SizedBox(height: AppSpacing.sm),
                const _Social(),
                RlSectionHeader(label: strings.profileBestScoreSection),
                _BestScore(history: history),
                RlSectionHeader(label: strings.profileAllTimeSection),
                _AllTime(history: history),
              ],
            ),
          ),
          if (history != null && history.tracks.isNotEmpty)
            DrivenTracksStrip(history: history),
        ],
      ),
    );
  }
}

/// Photo, name, username, and how long they have been at it. On the page
/// rather than in a card: this is the heading, not one more group of facts.
class _Identity extends StatelessWidget {
  const _Identity({
    required this.profile,
    required this.localPhotoPath,
    required this.history,
  });

  final ApiProfile profile;
  final String? localPhotoPath;
  final DriverHistory? history;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final int sessions = history?.sessionCount ?? 0;
    final DateTime? first = history?.firstSession;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          RlAvatar(
            diameter: 68,
            path: localPhotoPath,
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
                    color: context.palette.accent,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (sessions > 0) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    first == null
                        ? strings.profileSessionCount(sessions)
                        : strings.profileSessionsSince(
                            sessions,
                            DateFormatting.monthYear(
                              first.toLocal(),
                              strings.localeName,
                            ),
                          ),
                    style: context.typography.bodySmall,
                  ),
                ],
                _Visibility(
                  isPublic: profile.visibility == ProfileVisibility.public,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Followers, following, and anyone waiting for an answer.
class _Social extends ConsumerWidget {
  const _Social();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ApiSocialCounts? counts = ref.watch(socialCountsProvider).valueOrNull;
    final int requests = counts?.requests ?? 0;
    VoidCallback open(DriverListKind kind) =>
        () => Navigator.of(context).push(DriverListScreen.route(kind));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            children: <Widget>[
              Expanded(
                child: SocialFigures(
                  followers: counts?.followers,
                  following: counts?.following,
                  onFollowers: open(DriverListKind.followers),
                  onFollowing: open(DriverListKind.following),
                ),
              ),
              RlIconButton(
                icon: const RlGlyph(RlGlyphs.search),
                semanticLabel: strings.driversFindTitle,
                onPressed: () =>
                    Navigator.of(context).push(FindDriversScreen.route()),
              ),
            ],
          ),
        ),
        if (requests > 0) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlGroup(
            children: <Widget>[
              RlListRow(
                label: strings.profileRequests(requests),
                subtitle: strings.profileRequestsBody,
                glyph: RlGlyphs.person,
                trailing: RlCountBadge(count: requests),
                onTap: open(DriverListKind.requests),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Whether anyone can see this profile, and the way to change it.
class _Visibility extends StatelessWidget {
  const _Visibility({required this.isPublic});

  final bool isPublic;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: () =>
          Navigator.of(context).push(PrivacySettingsScreen.route()),
      darkenOnPress: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (isPublic)
              Icon(Icons.public_rounded, size: 13, color: palette.inkMuted)
            else
              RlGlyph(RlGlyphs.lock, size: 13, color: palette.inkMuted),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                isPublic ? strings.profileIsPublic : strings.profileIsPrivate,
                style: context.typography.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.xxs),
            RlGlyph(RlGlyphs.chevronRight, size: 12, color: palette.inkMuted),
          ],
        ),
      ),
    );
  }
}

class _BestScore extends ConsumerWidget {
  const _BestScore({required this.history});

  final DriverHistory? history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DriverHistory? history = this.history;
    // On a new phone the sessions take a moment to arrive, and telling a
    // driver with years of them to go and finish one would be wrong.
    final bool isWaiting =
        history == null ||
        history.sessionCount == 0 &&
            (ref.watch(
                  sessionSyncControllerProvider.select(
                    (SessionSyncState sync) => sync.isSyncing,
                  ),
                ) ||
                (ref.watch(driverStatsProvider).valueOrNull?.distanceM ?? 0) >
                    0);
    if (isWaiting) return const _Placeholder();

    final StoredSession? best = history.best;
    if (best == null) {
      return RlCard(
        child: Text(
          context.strings.profileNoScores,
          style: context.typography.bodyMedium,
        ),
      );
    }
    return BestScoreCard(
      history: history,
      best: best,
      config: ref.watch(trackConfigsByIdProvider)[best.trackConfigId],
    );
  }
}

class _AllTime extends ConsumerWidget {
  const _AllTime({required this.history});

  final DriverHistory? history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiDriverStats> stats = ref.watch(driverStatsProvider);

    return switch (stats) {
      AsyncValue<ApiDriverStats>(valueOrNull: final ApiDriverStats value) =>
        AllTimeTotals(stats: value, history: history),
      AsyncError<ApiDriverStats>(:final Object error) => RlNotice(
        message: AppFailure.of(error).describe(strings),
        actionLabel: strings.actionTryAgain,
        isBusy: stats.isLoading,
        onAction: () => ref.invalidate(driverStatsProvider),
      ),
      _ => const _Placeholder(),
    };
  }
}

/// Holds a card's space until its figures arrive.
class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) => const RlCard(
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: RlSkeleton(width: 160, height: 92),
    ),
  );
}
