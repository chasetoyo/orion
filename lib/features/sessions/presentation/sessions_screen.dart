import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/date_formatting.dart';
import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/recorded_session.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_refresh_control.dart';
import '../../../widgets/rl_reveal_header.dart';
import '../../../widgets/rl_search_field.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_swipe_action.dart';
import '../../../widgets/rl_tab_bar.dart';
import '../../shell/application/upload_scheduler.dart';
import '../../shell/presentation/widgets/tab_header.dart';
import '../../shell/shell_tab.dart';
import '../application/session_filters.dart';
import '../application/session_listing.dart';
import '../application/session_removal_controller.dart';
import '../application/session_sync_controller.dart';
import '../application/sessions_providers.dart';
import 'session_summary_screen.dart';
import 'widgets/pending_session_sheet.dart';
import 'widgets/session_filter_sheet.dart';
import 'widgets/session_import_sheet.dart';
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

  Future<void> _import() async {
    final NavigatorState navigator = Navigator.of(context);
    final String? id = await showSessionImportSheet(context);
    if (id == null || !mounted) return;
    await navigator.push(SessionSummaryScreen.route(id));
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

    return RlRevealHeader(
      header: TabHeader(
        title: strings.sessionsTitle,
        trailing: RlIconButton(
          icon: RlGlyph(RlGlyphs.plus, color: context.palette.ink),
          semanticLabel: strings.sessionsImportAction,
          onPressed: _import,
        ),
      ),
      headerHeight: 72,
      height: 48,
      controls: Row(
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
          TabFilterButton(
            semanticLabel: strings.sessionsFilterSemantic,
            active: filters.activeCount > 0,
            onPressed: () => showSessionFilterSheet(context),
          ),
        ],
      ),
      child: CustomScrollView(
        // RlRefreshControl needs genuine overscroll to trigger, which the
        // default ClampingScrollPhysics on Android never produces — see the
        // warning on RlRefreshControl itself.
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: <Widget>[
          RlRefreshControl(
            topInset: RlRevealHeader.band(48),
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

          RlRevealHeader.spacer(48),

          if (sync.failure != null &&
              (listings.valueOrNull?.isNotEmpty ?? false))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.sm,
                  AppSpacing.gutter,
                  0,
                ),
                child: RlNotice(message: strings.errorNetwork),
              ),
            ),

          if (removalFailure != null)
            SliverToBoxAdapter(
              child: RlPageWidth(
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.gutter,
                    right: AppSpacing.gutter,
                    bottom: AppSpacing.gutter,
                  ),
                  child: RlNotice(message: strings.sessionsRemoveFailed),
                ),
              ),
            ),

          ...listings.when(
            loading: () => <Widget>[
              const SliverFillRemaining(child: SizedBox()),
            ],
            error: (Object error, StackTrace _) => <Widget>[
              RlSliverEmptyState(
                child: RlEmptyState(
                  glyph: RlGlyphs.cloudOff,
                  title: strings.sessionsErrorTitle,
                  message: strings.sessionsErrorBody,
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

          SliverPadding(
            // The tab bar floats over the body rather than docking to it, so
            // the list has to clear the capsule itself.
            padding: EdgeInsets.only(bottom: RlTabBar.reservedHeight(context)),
          ),
        ],
      ),
    );
  }

  List<Widget> _slivers({
    required List<SessionListing> sessions,
    required SessionFilters filters,
    required SessionSyncState sync,
    required AppStrings strings,
  }) {
    if (sessions.isNotEmpty) {
      final SessionGrouping grouping = filters.sort.grouping;
      final List<_ListEntry> entries = _entries(
        groups: groupSessions(listings: sessions, grouping: grouping),
        grouping: grouping,
        strings: strings,
      );

      return <Widget>[
        RlSliverPageWidth(
          sliver: SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (BuildContext context, int index) =>
                switch (entries[index]) {
                  // Staggered on the same clock as the rows, so a section
                  // arrives with its heading rather than under one that is
                  // already sitting there.
                  _HeadingEntry(:final String label) => RlEntrance(
                    index: index,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.page,
                        AppSpacing.page,
                        AppSpacing.page,
                        AppSpacing.sm,
                      ),
                      child: RlSectionHeader(
                        label: label,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  _RowEntry(
                    :final SessionListing listing,
                    :final SessionGrouping grouping,
                  ) =>
                    RlEntrance(
                      // Keyed by identity, not position: a pending row sits at
                      // the top until it is reaped, and without a key Flutter
                      // would reuse its element for whatever synced row shifts
                      // up into that slot — two different row shapes at one
                      // index.
                      key: ValueKey<String>(listing.id),
                      index: index,
                      child: RlSwipeAction(
                        actionLabel: strings.sessionsRemoveConfirm,
                        onTriggered: () => _confirmRemove(listing),
                        child: SessionRow(
                          listing: listing,
                          grouping: grouping,
                          onTap: () => switch (listing) {
                            SyncedSessionListing(
                              :final StoredSession session,
                            ) =>
                              Navigator.of(
                                context,
                              ).push(SessionSummaryScreen.route(session.id)),
                            // No server session to open yet, so the sheet is
                            // the detail view: what was recorded, and why it
                            // is waiting.
                            PendingSessionListing(
                              :final RecordedSession recording,
                            ) =>
                              showPendingSessionSheet(context, recording),
                          },
                        ),
                      ),
                    ),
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
      RlSliverEmptyState(
        child: isFiltered
            ? RlEmptyState(
                glyph: RlGlyphs.search,
                title: strings.sessionsNoMatchTitle,
                message: strings.sessionsNoMatchBody,
                actionLabel: strings.sessionsFilterClear,
                onAction: () {
                  ref.read(sessionFiltersProvider.notifier)
                    ..setQuery('')
                    ..clear();
                },
              )
            : sync.failure != null
            ? RlEmptyState(
                glyph: RlGlyphs.cloudOff,
                title: strings.sessionsErrorTitle,
                message: strings.sessionsErrorBody,
                actionLabel: strings.actionTryAgain,
                onAction: () => ref
                    .read(sessionSyncControllerProvider.notifier)
                    .refreshManually(),
              )
            : RlEmptyState(
                glyph: RlGlyphs.flag,
                title: sync.isSyncing
                    ? strings.sessionsLoadingTitle
                    : strings.sessionsEmptyTitle,
                message: sync.isSyncing
                    ? strings.sessionsLoadingBody
                    : strings.sessionsEmptyBody,
                actionLabel: sync.isSyncing
                    ? null
                    : strings.sessionsEmptyAction,
                onAction: () => ref
                    .read(shellTabProvider.notifier)
                    .select(ShellTab.lapTimer),
              ),
      ),
    ];
  }
}

/// One item in the flat sliver: either a section heading or a session.
///
/// Flattened rather than nested because a sliver list builds by index, and a
/// sliver per group would rebuild every group's children whenever one of them
/// changed.
sealed class _ListEntry {
  const _ListEntry();
}

class _HeadingEntry extends _ListEntry {
  const _HeadingEntry(this.label);

  final String label;
}

class _RowEntry extends _ListEntry {
  const _RowEntry({required this.listing, required this.grouping});

  final SessionListing listing;

  /// What the heading above this row already says, so the row can drop it.
  final SessionGrouping grouping;
}

/// Turns sections into the flat run of headings and rows the sliver builds.
List<_ListEntry> _entries({
  required List<SessionGroup> groups,
  required SessionGrouping grouping,
  required AppStrings strings,
}) {
  return <_ListEntry>[
    for (final SessionGroup group in groups) ...<_ListEntry>[
      _HeadingEntry(_label(group, grouping, strings)),
      for (final SessionListing listing in group.listings)
        _RowEntry(
          listing: listing,
          // The pending section is headed by its state, not by a date or a
          // track, so its rows still have both to say.
          grouping: group.isPending ? SessionGrouping.none : grouping,
        ),
    ],
  ];
}

String _label(
  SessionGroup group,
  SessionGrouping grouping,
  AppStrings strings,
) {
  if (group.isPending) return strings.sessionsGroupPending;
  if (group.date case final DateTime date) {
    return DateFormatting.monthYear(date, strings.localeName);
  }
  if (group.trackName case final String name) return name;
  // Neither means the trailing catch-all, and what is missing from it depends
  // on what the list was divided by.
  return grouping == SessionGrouping.date
      ? strings.sessionsGroupUndated
      : strings.sessionsUnknownTrack;
}
