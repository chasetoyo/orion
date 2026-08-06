import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/stored_track.dart';
import '../../../services/links/link_providers.dart';
import '../../../services/maps/map_providers.dart';
import '../../../services/maps/map_tile_source.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_map.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../lap_timer/application/selected_track_controller.dart';
import '../../shell/shell_tab.dart';
import '../application/track_editor_target.dart';
import 'track_editor_screen.dart';
import 'widgets/track_layout_geometry.dart';
import 'widgets/track_map_overlay.dart';

/// A layout on the map, before committing to it.
///
/// The drawn icon in the list says what the shape is; this says where it is.
/// Which paddock entrance, which side of the ring road, whether the start
/// line the catalog holds is the one on the pit straight — none of that is
/// answerable from a 44-pixel outline on a white row, and all of it matters
/// before a driver drives somewhere.
///
/// So the layout row leads here rather than selecting outright, and the choice
/// is made against the map: take this one, or go back and look at another.
class TrackMapScreen extends ConsumerStatefulWidget {
  const TrackMapScreen({
    required this.trackId,
    required this.config,
    required this.trackName,
    this.centre,
    super.key,
  });

  static Route<void> route({
    required String trackId,
    required StoredTrackConfig config,
    required String trackName,
    GeoPoint? centre,
  }) {
    return MaterialPageRoute<void>(
      builder: (_) => TrackMapScreen(
        trackId: trackId,
        config: config,
        trackName: trackName,
        centre: centre,
      ),
    );
  }

  final String trackId;
  final StoredTrackConfig config;
  final String trackName;

  /// The venue's own position, for a layout with no geometry of its own — a
  /// map of the right place still beats no map.
  final GeoPoint? centre;

  @override
  ConsumerState<TrackMapScreen> createState() => _TrackMapScreenState();
}

class _TrackMapScreenState extends ConsumerState<TrackMapScreen> {
  /// Parsed once. The geometry columns are JSON text in the local database,
  /// and re-reading them on every camera change would mean re-parsing them
  /// sixty times a second through a pinch.
  late final TrackOutline? _outline = TrackOutline.resolve(widget.config);

  /// How much ground to show around a track we can only place by its centre.
  /// A club circuit fits inside this; a full-length one will need a pinch out,
  /// which is better than opening zoomed past it.
  static const Distance _venueRadius = Distance.fromKilometres(1);

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final GeoPoint? centre = widget.centre;
    final GeoBounds? bounds =
        _outline?.bounds ??
        (centre == null ? null : GeoBounds.around(centre, _venueRadius));

    return RlScaffold(
      appBar: RlAppBar(
        title: widget.config.name,
        eyebrow: widget.trackName,
        showBackButton: true,
        actions: <Widget>[
          // Only a layout this driver made: the server refuses the rest, and
          // an action that always fails is worse than no action.
          if (widget.config.isMine)
            RlIconButton.plain(
              icon: const Icon(Icons.edit_outlined),
              semanticLabel: strings.trackEditLayoutAction,
              onPressed: () => Navigator.of(context).push(
                TrackEditorScreen.route(
                  EditConfig(
                    trackId: widget.trackId,
                    configId: widget.config.id,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: bounds == null
          ? RlEmptyState(
              icon: Icons.map_outlined,
              title: strings.trackMapEmptyTitle,
              message: strings.trackMapEmptyBody,
            )
          : _Map(outline: _outline, bounds: bounds),
      bottomBar: _Actions(configId: widget.config.id),
    );
  }
}

class _Map extends ConsumerWidget {
  const _Map({required this.outline, required this.bounds});

  final TrackOutline? outline;
  final GeoBounds bounds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final MapTileSource tiles = ref.watch(mapTileSourceProvider);
    final TrackOutline? outline = this.outline;

    return RlMap(
      tiles: tiles,
      bounds: bounds,
      attribution: strings.mapAttribution,
      attributionSemanticLabel: strings.mapAttributionSemantics,
      recentreSemanticLabel: strings.mapRecentre,
      // Credit is a condition of using the tiles, and a notice nobody can
      // follow is only half of it.
      onAttributionTap: () =>
          ref.read(linkServiceProvider).open(tiles.copyright),
      overlayBuilder: outline == null
          ? null
          : (BuildContext context, MapCamera camera) =>
                TrackMapOverlay(outline: outline, camera: camera),
    );
  }
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.configId});

  final String configId;

  /// Picks this layout for the lap timer and takes the driver there.
  ///
  /// Pops all the way back to the shell rather than to the layout list: the
  /// choice is made, and unwinding through two screens the driver is done with
  /// would only leave them somewhere to un-choose it from.
  Future<void> _select(BuildContext context, WidgetRef ref) async {
    await ref.read(selectedTrackConfigIdProvider.notifier).select(configId);
    ref.read(shellTabProvider.notifier).select(ShellTab.lapTimer);
    if (context.mounted) {
      Navigator.of(context).popUntil((Route<void> r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.md,
            AppSpacing.gutter,
            AppSpacing.md,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: RlButton(
                  label: strings.actionBack,
                  variant: RlButtonVariant.secondary,
                  onPressed: Navigator.of(context).maybePop,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: RlButton(
                  label: strings.trackMapSelect,
                  onPressed: () => _select(context, ref),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
