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
import '../../../services/location/location_providers.dart';
import '../../../services/maps/map_providers.dart';
import '../../../services/maps/map_tile_source.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_map.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../lap_timer/application/track_bounds.dart';
import '../application/layout_draft.dart';
import '../application/location_access_controller.dart';
import '../application/track_editor_controller.dart';
import '../application/track_editor_target.dart';
import '../application/tracks_providers.dart';
import 'track_editor_details_screen.dart';
import 'widgets/track_editor_dock.dart';
import 'widgets/track_editor_marks.dart';
import 'widgets/track_editor_overlay.dart';

/// Drawing a layout on a map.
///
/// The catalog is 295 seeded circuits, all American, and a driver at an
/// airfield sprint or a car park autocross is not in it. Rather than wait for
/// the catalog to grow, they can place their own start line and drive it the
/// same afternoon — and at a circuit that *is* in the catalog, add the layout
/// the catalog does not carry.
///
/// Placed on a map rather than driven. Driving it and deriving the geometry is
/// the better answer for a real circuit and is what `cmd/derive-geometry` does
/// server-side once sessions exist — but it needs sessions, and a driver
/// standing in the paddock before their first run has none. Tapping a map
/// needs nothing but the map.
///
/// The chrome is arranged around the map rather than over it: a header band at
/// the top, the tools along the bottom where a thumb is, and the map's own
/// controls down the right edge. The middle — which is the part being drawn on
/// — is left alone.
class TrackEditorScreen extends ConsumerStatefulWidget {
  const TrackEditorScreen({required this.target, super.key});

  static Route<String?> route(TrackEditorTarget target) =>
      MaterialPageRoute<String?>(
        builder: (_) => TrackEditorScreen(target: target),
      );

  final TrackEditorTarget target;

  @override
  ConsumerState<TrackEditorScreen> createState() => _TrackEditorScreenState();
}

class _TrackEditorScreenState extends ConsumerState<TrackEditorScreen> {
  /// How much ground to frame when there is nothing placed yet. A club circuit
  /// fits inside this; anything bigger takes one pinch, which beats opening
  /// zoomed past the whole venue.
  static const Distance _venueRadius = Distance.fromKilometres(1);

  /// What "jump to this mark" means. Close enough to drag a post accurately,
  /// wide enough to see what it is attached to.
  static const Distance _jumpRadius = Distance.fromMetres(150);

  /// The header's own height, so the map's control column clears it.
  static const double _headerHeight = 44 + AppSpacing.md * 2;

  /// Held rather than recomputed from the draft. [RlMap] re-frames whenever its
  /// bounds change, so deriving them from what has been placed made the map
  /// jump on every tap. Set once when there is finally something to look at,
  /// and afterwards only when the marks sheet asks to jump to a mark.
  GeoBounds? _frame;

  TrackEditorController get _controller =>
      ref.read(trackEditorControllerProvider(widget.target).notifier);

  Future<void> _confirmLeave() async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final LayoutDraft draft = ref
        .read(trackEditorControllerProvider(widget.target))
        .draft;

    // Nothing drawn is not a decision worth interrupting.
    if (draft.isEmpty) {
      navigator.pop();
      return;
    }

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      title: strings.trackEditorDiscardTitle,
      message: strings.trackEditorDiscardBody,
      confirmLabel: strings.trackEditorDiscardConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed == true) navigator.pop();
  }

  Future<void> _next() async {
    final String? savedTrackId = await Navigator.of(
      context,
    ).push<String?>(TrackEditorDetailsScreen.route(widget.target));
    if (savedTrackId != null && mounted) {
      Navigator.of(context).pop(savedTrackId);
    }
  }

  Future<void> _openMarks() async {
    final TrackEditorState editor = ref.read(
      trackEditorControllerProvider(widget.target),
    );
    final MarkRef? picked = await showTrackEditorMarks(
      context: context,
      draft: editor.draft,
      tool: editor.tool,
    );
    if (picked != null && mounted) _jumpTo(picked);
  }

  /// Picking a mark from the list pans to it: the list is how a mark that has
  /// been panned off screen is reached, and selecting one you cannot see would
  /// leave nothing to drag.
  void _jumpTo(MarkRef markRef) {
    _controller.select(markRef);
    final GeoPoint? point = ref
        .read(trackEditorControllerProvider(widget.target))
        .draft
        .pointOf(markRef);
    if (point == null) return;
    setState(() => _frame = GeoBounds.around(point, _jumpRadius));
  }

  /// The frame the map opens on, chosen once.
  GeoBounds? _initialFrame(TrackEditorState editor, GeoPoint? here) {
    // What was seeded, for an edit.
    final GeoBounds? drawn = editor.draft.bounds;
    if (drawn != null) return drawn;

    // A new layout on a track we already hold: frame the venue, on an empty
    // canvas — the other layouts are not what is being drawn.
    final String? trackId = widget.target.trackId;
    if (trackId != null) {
      final StoredTrack? track = ref
          .watch(trackByIdProvider(trackId))
          .valueOrNull;
      final StoredTrackConfig? config = track?.defaultConfig;
      if (track != null && config != null) {
        final GeoBounds? venue = trackBoundsFor(
          config: config,
          trackCentre: track.center,
        );
        if (venue != null) return venue;
      }
    }

    return here == null ? null : GeoBounds.around(here, _venueRadius);
  }

  /// [EditTrack] never gets here — it places no geometry, so its callers open
  /// the details screen directly — but the switch still has to name it.
  String _title(AppStrings strings) => switch (widget.target) {
    NewTrack() => strings.trackEditorTitle,
    EditTrack() => strings.trackEditTrackTitle,
    NewConfig() => strings.trackEditorTitleNewLayout,
    EditConfig() => strings.trackEditorTitleEditLayout,
  };

  @override
  Widget build(BuildContext context) {
    final TrackEditorState editor = ref.watch(
      trackEditorControllerProvider(widget.target),
    );
    final GeoPoint? here = ref.watch(currentPositionProvider).valueOrNull;

    _frame ??= _initialFrame(editor, here);
    final GeoBounds? frame = _frame;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _confirmLeave();
      },
      child: RlScaffold(
        body: frame == null
            ? const _NeedsLocation()
            : Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  _Editor(
                    target: widget.target,
                    draft: editor.draft,
                    bounds: frame,
                    canUndo: editor.canUndo,
                    controlsInset: const EdgeInsets.only(
                      top: _headerHeight,
                      bottom: TrackEditorDock.reservedHeight,
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.topCenter,
                    child: _Header(
                      title: _title(context.strings),
                      onBack: _confirmLeave,
                      onNext: _next,
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.bottomCenter,
                    child: TrackEditorDock(
                      draft: editor.draft,
                      tool: editor.tool,
                      onToolChanged: _controller.setTool,
                      onOpenMarks: _openMarks,
                      onDeleteSelected: _controller.deleteSelected,
                      onDeselect: () => _controller.select(null),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Back, what is being drawn, and the way on.
///
/// "Next" is a labelled button rather than the bare arrow it used to be. An
/// unlabelled chevron in the opposite corner from an unlabelled back arrow is
/// two guesses, and this one leaves the map step for good.
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.onBack,
    required this.onNext,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            RlIconButton(
              icon: Icon(Icons.arrow_back_rounded, color: palette.ink),
              semanticLabel: strings.actionBack,
              onPressed: onBack,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surface.withValues(alpha: 0.92),
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.pill),
                  ),
                  border: Border.all(color: palette.hairline),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.labelLarge?.copyWith(
                      color: palette.ink,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            RlButton(
              label: strings.trackEditorNext,
              size: RlButtonSize.compact,
              icon: Icons.arrow_forward_rounded,
              expand: false,
              onPressed: onNext,
            ),
          ],
        ),
      ),
    );
  }
}

/// No position and nothing placed, so there is no map to draw on.
class _NeedsLocation extends ConsumerWidget {
  const _NeedsLocation();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return RlEmptyState(
      icon: Icons.location_searching_rounded,
      title: strings.trackEditorNoLocationTitle,
      message: strings.trackEditorNoLocationBody,
      actionLabel: strings.tracksLocationAllow,
      onAction: ref.read(locationAccessControllerProvider.notifier).request,
    );
  }
}

class _Editor extends ConsumerWidget {
  const _Editor({
    required this.target,
    required this.draft,
    required this.bounds,
    required this.canUndo,
    required this.controlsInset,
  });

  final TrackEditorTarget target;
  final LayoutDraft draft;
  final GeoBounds bounds;
  final bool canUndo;
  final EdgeInsets controlsInset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final MapTileSource tiles = ref.watch(mapTileSourceProvider);
    final TrackEditorController controller = ref.read(
      trackEditorControllerProvider(target).notifier,
    );

    return RlMap(
      tiles: tiles,
      bounds: bounds,
      attribution: strings.mapAttribution,
      attributionSemanticLabel: strings.mapAttributionSemantics,
      recentreSemanticLabel: strings.mapRecentre,
      zoomInSemanticLabel: strings.trackEditorZoomIn,
      zoomOutSemanticLabel: strings.trackEditorZoomOut,
      controlsInset: controlsInset,
      leadingControls: <Widget>[
        RlIconButton.plain(
          icon: Icon(Icons.undo_rounded, size: 22, color: palette.ink),
          semanticLabel: strings.trackEditorUndo,
          onPressed: canUndo ? controller.undo : null,
        ),
      ],
      onAttributionTap: () =>
          ref.read(linkServiceProvider).open(tiles.copyright),
      overlayBuilder: (BuildContext context, MapCamera camera) {
        // The overlay claims taps, and drags that land on a mark, and leaves
        // everything else to the map's own recogniser underneath — so placing a
        // mark and panning to find the next one stay the same gesture surface.
        return TrackEditorOverlay(
          draft: draft,
          camera: camera,
          onTap: (GeoPoint point, double tolerance) =>
              controller.tapAt(point, toleranceMetres: tolerance),
          onGrab: (GeoPoint point, double tolerance) =>
              controller.grabAt(point, toleranceMetres: tolerance),
          onDrag: controller.moveSelected,
        );
      },
    );
  }
}
