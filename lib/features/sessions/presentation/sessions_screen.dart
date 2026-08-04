import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_chip.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_floating_header.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_refresh_control.dart';
import '../../../widgets/rl_search_field.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_swipe_action.dart';
import '../../shell/application/upload_scheduler.dart';
import '../application/session_filters.dart';
import '../application/session_listing.dart';
import '../application/session_removal_controller.dart';
import '../application/session_sync_controller.dart';
import '../application/sessions_providers.dart';
import 'session_summary_screen.dart';
import 'widgets/pending_session_sheet.dart';
import 'widgets/session_filter_sheet.dart';
import 'widgets/session_row.dart';

/// The session history.
///
/// Same architecture as `TracksScreen`: everything on screen is served from
/// the local database, and the network only fills that database, so the list
/// works at a paddock with no signal.
class SessionsScreen extends ConsumerStatefulWidget {
  const SessionsScreen({super.key});

  @override
  ConsumerState<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends ConsumerState<SessionsScreen>
    with TickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
    // Sync when the tab is first built rather than during bootstrap: these
    // endpoints need a bearer token, and at bootstrap the auth gate hasn't
    // decided whether anyone is signed in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(sessionSyncControllerProvider.notifier).sync());
    });
  }

  Future<void> _confirmRemove(SessionListing listing) async {
    final AppStrings strings = context.strings;

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.sessionsRemoveSheetTitle,
      message: strings.sessionsRemoveSheetBody(
        listing.trackName ?? strings.sessionsUnknownTrack,
      ),
      confirmLabel: strings.sessionsRemoveConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    // Dismissal returns null, not false.
    if (confirmed != true || !mounted) return;

    // A failure is reported by the notice above the list, driven by state.
    // The row itself disappears through the store's stream on success, so
    // there is nothing to do here either way.
    await ref.read(sessionRemovalControllerProvider.notifier).remove(listing);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppFailure? removalFailure = ref.watch(
      sessionRemovalControllerProvider,
    );
    final SessionFilters filters = ref.watch(sessionFiltersProvider);
    final SessionSyncState sync = ref.watch(sessionSyncControllerProvider);
    final AsyncValue<List<SessionListing>> listings = ref.watch(
      visibleSessionsProvider,
    );

    return CustomScrollView(
      // RlRefreshControl needs genuine overscroll to trigger, which the
      // default ClampingScrollPhysics on Android never produces — see the
      // warning on RlRefreshControl itself.
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: <Widget>[
        RlRefreshControl(
          // A pull means "get me up to date", which includes anything still
          // waiting to go up — so it flushes the upload queue first, and
          // bypasses the scheduler's cooldown because the user asked.
          onRefresh: () async {
            await ref.read(uploadSchedulerProvider.notifier).uploadNow();
            await ref
                .read(sessionSyncControllerProvider.notifier)
                .refreshManually();
          },
        ),

        SliverPersistentHeader(
          floating: true,
          delegate: RlFloatingHeaderDelegate(
            height: 46,
            vsync: this,
            child: _SearchBar(filters: filters),
          ),
        ),

        if (sync.failure != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                0,
              ),
              child: RlNotice(message: strings.sessionsSyncFailed),
            ),
          ),

        if (removalFailure != null)
          SliverToBoxAdapter(
            child: RlPageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.sm,
                  AppSpacing.gutter,
                  0,
                ),
                child: RlNotice(message: strings.sessionsRemoveFailed),
              ),
            ),
          ),

        ...listings.when(
          loading: () => <Widget>[const SliverFillRemaining(child: SizedBox())],
          error: (Object error, StackTrace _) => <Widget>[
            SliverFillRemaining(
              hasScrollBody: false,
              child: RlEmptyState(
                icon: Icons.timer_outlined,
                title: strings.errorTitle,
                message: strings.errorUnknown,
              ),
            ),
          ],
          data: (List<SessionListing> sessions) => _slivers(
            sessions: sessions,
            filters: filters,
            sync: sync,
            strings: strings,
          ),
        ),

        const SliverPadding(padding: EdgeInsets.only(bottom: AppSpacing.xl)),
      ],
    );
  }

  List<Widget> _slivers({
    required List<SessionListing> sessions,
    required SessionFilters filters,
    required SessionSyncState sync,
    required AppStrings strings,
  }) {
    if (sessions.isNotEmpty) {
      return <Widget>[
        RlSliverPageWidth(
          sliver: SliverList.separated(
            itemCount: sessions.length,
            separatorBuilder: (BuildContext context, int _) => Divider(
              height: 1,
              indent: AppSpacing.gutter,
              endIndent: AppSpacing.gutter,
              color: context.palette.hairline,
            ),
            itemBuilder: (BuildContext context, int index) {
              final SessionListing listing = sessions[index];
              return RlEntrance(
                // Keyed by identity, not position: a pending row sits at the
                // top until it is reaped, and without a key Flutter would
                // reuse its element for whatever synced row shifts up into
                // that slot — two different row shapes at one index.
                key: ValueKey<String>(listing.id),
                index: index,
                child: RlSwipeAction(
                  actionLabel: strings.sessionsRemoveConfirm,
                  onTriggered: () => _confirmRemove(listing),
                  child: SessionRow(
                    listing: listing,
                    onTap: () => switch (listing) {
                      SyncedSessionListing(:final StoredSession session) =>
                        Navigator.of(
                          context,
                        ).push(SessionSummaryScreen.route(session.id)),
                      // No server session to open yet, so the sheet is the
                      // detail view: what was recorded, and why it is waiting.
                      PendingSessionListing(:final RecordedSession recording) =>
                        showPendingSessionSheet(context, recording),
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ];
    }

    // Nothing to show, but the two reasons are different and deserve
    // different copy: an empty catalog is a sync problem, an empty result is
    // a filter the user set and can undo.
    final bool isFiltered = !filters.isDefault || filters.query.isNotEmpty;
    return <Widget>[
      SliverFillRemaining(
        hasScrollBody: false,
        child: isFiltered
            ? RlEmptyState(
                icon: Icons.search_off_rounded,
                title: strings.sessionsNoMatchTitle,
                message: strings.sessionsNoMatchBody,
                actionLabel: strings.sessionsFilterClear,
                onAction: () {
                  ref.read(sessionFiltersProvider.notifier)
                    ..setQuery('')
                    ..clear();
                },
              )
            : RlEmptyState(
                icon: Icons.timer_outlined,
                title: sync.isSyncing
                    ? strings.sessionsLoadingTitle
                    : strings.sessionsEmptyTitle,
                message: sync.isSyncing
                    ? strings.sessionsLoadingBody
                    : strings.sessionsEmptyBody,
              ),
      ),
    ];
  }
}

/// The floating header's content: search plus the sort/filter trigger.
class _SearchBar extends ConsumerWidget {
  const _SearchBar({required this.filters});

  final SessionFilters filters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return Row(
      children: <Widget>[
        Expanded(
          child: RlSearchField(
            hint: strings.sessionsSearchHint,
            value: filters.query,
            clearSemanticLabel: strings.sessionsSearchClear,
            onChanged: ref.read(sessionFiltersProvider.notifier).setQuery,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        RlChip(
          label: filters.activeCount == 0
              ? strings.sessionsSortFilterAction
              : strings.sessionsFilterActiveCount(filters.activeCount),
          icon: Icons.tune_rounded,
          selected: filters.activeCount > 0,
          onTap: () => showSessionFilterSheet(context),
        ),
      ],
    );
  }
}
