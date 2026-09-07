import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_chip.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_fab.dart';
import '../../../widgets/rl_floating_header.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_refresh_control.dart';
import '../../../widgets/rl_search_field.dart';
import '../../../widgets/rl_tab_bar.dart';
import '../../settings/application/units_controller.dart';
import '../application/location_access_controller.dart';
import '../application/track_editor_target.dart';
import '../application/track_filters.dart';
import '../application/track_listing.dart';
import '../application/track_sync_controller.dart';
import '../application/tracks_providers.dart';
import 'track_detail_screen.dart';
import 'track_editor_screen.dart';
import 'widgets/track_filter_sheet.dart';
import 'widgets/track_row.dart';

/// The track browser.
///
/// Everything on screen is served from the local database; the network only
/// fills that database. So the list works at a paddock with no signal, and
/// searching or re-sorting never waits on a request.
class TracksScreen extends ConsumerStatefulWidget {
  const TracksScreen({super.key});

  @override
  ConsumerState<TracksScreen> createState() => _TracksScreenState();
}

class _TracksScreenState extends ConsumerState<TracksScreen>
    with TickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
    // Sync when the tab is first built rather than during bootstrap: these
    // endpoints need a bearer token, and at bootstrap the auth gate hasn't
    // decided whether anyone is signed in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(trackSyncControllerProvider.notifier).sync());
      // The distance sort is the default, and it needs a position. Asking here
      // rather than at launch keeps the prompt next to the thing that explains
      // it — a list that is about to say "Nearest".
      unawaited(
        ref.read(locationAccessControllerProvider.notifier).requestIfUnasked(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final TrackFilters filters = ref.watch(trackFiltersProvider);
    final TrackSyncState sync = ref.watch(trackSyncControllerProvider);
    final AsyncValue<List<TrackListing>> listings = ref.watch(
      visibleTracksProvider,
    );

    return RlFabLayer(
      // Not in the shell's app bar, which is shared by all three tabs, and not
      // beside the filter chip, where it competed with search for a strip of
      // header that is already full. Drawing a track is this tab's one primary
      // action, so it gets the corner to itself.
      fab: RlFab(
        icon: Icons.add_location_alt_outlined,
        semanticLabel: strings.trackEditorAction,
        onPressed: () => _draw(context),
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
            onRefresh: () => ref
                .read(trackSyncControllerProvider.notifier)
                .refreshManually(),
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
                padding: const EdgeInsets.only(
                  left: AppSpacing.gutter,
                  right: AppSpacing.gutter,
                  bottom: AppSpacing.gutter,
                ),
                child: RlNotice(message: strings.errorNetwork),
              ),
            ),

          ...listings.when(
            loading: () => <Widget>[
              const SliverFillRemaining(child: SizedBox()),
            ],
            error: (Object error, StackTrace _) => <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: RlEmptyState(
                  icon: Icons.map_outlined,
                  title: strings.errorTitle,
                  message: strings.errorUnknown,
                ),
              ),
            ],
            data: (List<TrackListing> tracks) => _slivers(
              tracks: tracks,
              filters: filters,
              sync: sync,
              units: units,
              strings: strings,
            ),
          ),

          // Clears the floating action button and the floating tab bar below
          // it — both sit over the body rather than docking to it — so the
          // last row in the list is still readable and tappable.
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: RlTabBar.reservedHeight(context) + RlFab.diameter,
            ),
          ),
        ],
      ),
    );
  }

  /// Opens the editor, then goes straight to whatever was published.
  ///
  /// Published tracks land in the catalog through the sync the editor runs, so
  /// there is nothing to add here — but jumping to what was just made saves
  /// hunting for it in a list of hundreds.
  Future<void> _draw(BuildContext context) async {
    final NavigatorState navigator = Navigator.of(context);
    final String? created = await navigator.push<String?>(
      TrackEditorScreen.route(const NewTrack()),
    );
    if (created == null || !mounted) return;
    await navigator.push(TrackDetailScreen.route(created));
  }

  List<Widget> _slivers({
    required List<TrackListing> tracks,
    required TrackFilters filters,
    required TrackSyncState sync,
    required UnitSystem units,
    required AppStrings strings,
  }) {
    if (tracks.isNotEmpty) {
      return <Widget>[
        RlSliverPageWidth(
          // No separators: each row is its own surface now, and a rule between
          // two cards divides nothing that isn't already divided.
          sliver: SliverList.builder(
            itemCount: tracks.length,
            itemBuilder: (BuildContext context, int index) {
              final TrackListing listing = tracks[index];
              return RlEntrance(
                index: index,
                child: TrackRow(
                  listing: listing,
                  units: units,
                  onTap: () => Navigator.of(
                    context,
                  ).push(TrackDetailScreen.route(listing.track.id)),
                ),
              );
            },
          ),
        ),
      ];
    }

    // Nothing to show, but the two reasons are different and deserve different
    // copy: an empty catalog is a sync problem, an empty result is a filter
    // the user set and can undo.
    final bool isFiltered = !filters.isDefault || filters.query.isNotEmpty;
    return <Widget>[
      SliverFillRemaining(
        hasScrollBody: false,
        child: isFiltered
            ? RlEmptyState(
                icon: Icons.search_off_rounded,
                title: strings.tracksNoMatchTitle,
                message: strings.tracksNoMatchBody,
                actionLabel: strings.tracksFilterClear,
                onAction: () {
                  ref.read(trackFiltersProvider.notifier)
                    ..setQuery('')
                    ..clear();
                },
              )
            : RlEmptyState(
                icon: Icons.map_outlined,
                title: sync.isSyncing
                    ? strings.tracksLoadingTitle
                    : strings.tracksEmptyTitle,
                message: sync.isSyncing
                    ? strings.tracksLoadingBody
                    : strings.tracksEmptyBody,
              ),
      ),
    ];
  }
}

/// The floating header's content: search plus the sort/filter trigger.
class _SearchBar extends ConsumerWidget {
  const _SearchBar({required this.filters});

  final TrackFilters filters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return Row(
      children: <Widget>[
        Expanded(
          child: RlSearchField(
            hint: strings.tracksSearchHint,
            value: filters.query,
            clearSemanticLabel: strings.tracksSearchClear,
            onChanged: ref.read(trackFiltersProvider.notifier).setQuery,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        RlChip(
          label: filters.activeCount == 0
              ? strings.tracksSortFilterAction
              : strings.tracksFilterActiveCount(filters.activeCount),
          icon: Icons.tune_rounded,
          selected: filters.activeCount > 0,
          onTap: () => showTrackFilterSheet(context),
        ),
      ],
    );
  }
}
