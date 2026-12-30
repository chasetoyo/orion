import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_refresh_control.dart';
import '../../../widgets/rl_reveal_header.dart';
import '../../../widgets/rl_search_field.dart';
import '../../../widgets/rl_tab_bar.dart';
import '../../settings/application/units_controller.dart';
import '../../shell/presentation/widgets/tab_header.dart';
import '../application/location_access_controller.dart';
import '../application/track_filters.dart';
import '../application/track_listing.dart';
import '../application/track_sync_controller.dart';
import '../application/track_wizard_controller.dart';
import '../application/tracks_providers.dart';
import 'track_detail_screen.dart';
import 'track_wizard_screen.dart';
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

    return RlRevealHeader(
      header: TabHeader(
        title: strings.tracksTitle,
        // The tab's one primary action lives on the title row, beside the
        // name it acts on, instead of floating over the list.
        trailing: RlIconButton(
          icon: RlGlyph(RlGlyphs.plus, color: context.palette.ink),
          semanticLabel: strings.trackEditorAction,
          onPressed: () => _draw(context),
        ),
      ),
      headerHeight: 72,
      height: 48,
      controls: Row(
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
          TabFilterButton(
            semanticLabel: strings.tracksSortFilterAction,
            active: filters.activeCount > 0,
            onPressed: () => showTrackFilterSheet(context),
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
            onRefresh: () => ref
                .read(trackSyncControllerProvider.notifier)
                .refreshManually(),
          ),

          RlRevealHeader.spacer(48),

          // An empty catalogue says it in the middle of the screen instead.
          if (sync.failure != null &&
              (listings.valueOrNull?.isNotEmpty ?? false))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(
                  left: AppSpacing.gutter,
                  right: AppSpacing.gutter,
                  bottom: AppSpacing.gutter,
                ),
                child: RlNotice(message: sync.failure!.describe(strings)),
              ),
            ),

          ...listings.when(
            loading: () => <Widget>[
              const SliverFillRemaining(child: SizedBox()),
            ],
            error: (Object error, StackTrace _) => <Widget>[
              RlSliverEmptyState(
                child: RlFailureState(
                  error: error,
                  onRetry: () async => ref.invalidate(storedTracksProvider),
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

          // Clears the floating tab bar, which sits over the body rather than
          // docking to it, so the last row stays readable and tappable.
          SliverPadding(
            padding: EdgeInsets.only(bottom: RlTabBar.reservedHeight(context)),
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
      TrackWizardScreen.route(const NewTrackWizard()),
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
      RlSliverEmptyState(
        child: isFiltered
            ? RlEmptyState(
                glyph: RlGlyphs.search,
                title: strings.tracksNoMatchTitle,
                message: strings.tracksNoMatchBody,
                actionLabel: strings.tracksFilterClear,
                onAction: () {
                  ref.read(trackFiltersProvider.notifier)
                    ..setQuery('')
                    ..clear();
                },
              )
            : sync.failure != null
            ? RlFailureState(
                error: sync.failure,
                onRetry: ref
                    .read(trackSyncControllerProvider.notifier)
                    .refreshManually,
              )
            : RlEmptyState(
                glyph: RlGlyphs.track,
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
