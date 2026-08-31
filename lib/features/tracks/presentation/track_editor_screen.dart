import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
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
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_map.dart';
import '../../../widgets/rl_motion.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../lap_timer/application/track_bounds.dart';
import '../application/layout_draft.dart';
import '../application/location_access_controller.dart';
import '../application/track_editor_controller.dart';
import '../application/track_editor_target.dart';
import '../application/tracks_providers.dart';
import 'widgets/track_editor_header.dart';
import 'widgets/track_editor_overlay.dart';
import 'widgets/track_editor_panel.dart';
import 'widgets/track_editor_prompt.dart';

/// Authoring a track, one question at a time.
///
/// The catalog is seeded circuits, all American, and a driver at an airfield
/// sprint or a car park autocross is not in it. Rather than wait for the
/// catalog to grow, they can place their own timing lines and drive it the
/// same afternoon — and at a circuit that *is* in the catalog, add the layout
/// the catalog does not carry.
///
/// **What is authored is timing lines, not a shape.** A start line is what a
/// lap is measured between, splits are where it is broken up, and that is the
/// whole of what the lap timer reads. The circuit's outline is a by-product of
/// driving it: the first completed lap's GPS samples make a better drawing
/// than anyone could tap out on a phone, so the editor does not ask for one
/// and the track acquires its shape on its own afterwards.
///
/// Five steps, and not one-way. Back walks them in reverse and the step's own
/// button walks them forward, and nothing placed is lost by leaving a step —
/// which is what makes a sequence safe here. Placing a line at track speed in
/// sunlight is the real context, so the chrome is arranged around the map
/// rather than over it, and the middle is left alone.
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

  /// Held rather than recomputed from the draft. [RlMap] re-frames whenever its
  /// bounds change, so deriving them from what has been placed made the map
  /// jump on every tap. Set once when there is finally something to look at,
  /// and afterwards only when a jump asks for it.
  GeoBounds? _frame;

  // Owned here rather than rebuilt from state each frame: a field fed a fresh
  // controller on every keystroke loses the cursor to the end of the line,
  // which is unusable for correcting a typo mid-word.
  late final TextEditingController _name;
  late final TextEditingController _layoutName;

  TrackEditorController get _controller =>
      ref.read(trackEditorControllerProvider(widget.target).notifier);

  @override
  void initState() {
    super.initState();
    final TrackEditorState editor = ref.read(
      trackEditorControllerProvider(widget.target),
    );
    _name = TextEditingController(text: editor.name);
    _layoutName = TextEditingController(text: editor.layoutName);
  }

  @override
  void dispose() {
    _name.dispose();
    _layoutName.dispose();
    super.dispose();
  }

  /// Back means the previous step, until there is no previous step.
  Future<void> _back() async {
    final TrackEditorState editor = ref.read(
      trackEditorControllerProvider(widget.target),
    );
    if (editor.step != TrackEditorStep.start) {
      _controller.setStep(TrackEditorStep.values[editor.step.index - 1]);
      return;
    }
    await _confirmLeave();
  }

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

  /// Restarting the details step has to reach the text fields too — they own
  /// their own text, so clearing the state alone would leave the old name
  /// sitting in a box that no longer backs it.
  void _restart() {
    _controller.restartStep();
    final TrackEditorState editor = ref.read(
      trackEditorControllerProvider(widget.target),
    );
    if (editor.step == TrackEditorStep.details) {
      _name.clear();
      _layoutName.clear();
    }
  }

  Future<void> _save() async {
    final NavigatorState navigator = Navigator.of(context);
    final String? trackId = await _controller.save();
    // A refusal is reported inline by the review step's notice.
    if (trackId != null) navigator.pop(trackId);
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
        if (!didPop) _back();
      },
      child: RlScaffold(
        // The map does not move for the keyboard. Resizing the viewport
        // re-frames the camera on every frame of the slide, which re-projects
        // the whole tile grid to show the same ground — step 4's name field is
        // where that was felt. The panel pads itself over the keyboard
        // instead.
        resizeToAvoidBottomInset: false,
        body: frame == null
            ? const _NeedsLocation()
            : Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  _map(
                    frame,
                    EdgeInsets.only(
                      top: TrackEditorHeader.reservedHeight,
                      bottom: editor.step.isPlacing
                          ? TrackEditorPrompt.reservedHeight
                          : 0,
                    ),
                  ),
                  // Over the panel as well as the map: back has to stay
                  // reachable while the last two steps are open, because that
                  // is when a driver remembers a mis-placed split.
                  Align(
                    alignment: AlignmentDirectional.bottomCenter,
                    child: RlSwap(child: _body(editor)),
                  ),
                  Align(
                    alignment: AlignmentDirectional.topCenter,
                    child: TrackEditorHeader(
                      step: editor.step,
                      target: widget.target,
                      canRestart: editor.canRestartStep,
                      onBack: _back,
                      onRestart: _restart,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// The map subtree, held across rebuilds.
  ///
  /// It is the most expensive thing on the screen and it does not care what
  /// the driver is typing: watched from the inside, it only has to be rebuilt
  /// when the framing or the room left for its controls changes. Handing back
  /// the same widget for every other rebuild is what keeps a keystroke in step
  /// 4 from walking a tile grid.
  Widget? _mapWidget;
  GeoBounds? _mapBounds;
  EdgeInsets? _mapInset;

  Widget _map(GeoBounds bounds, EdgeInsets controlsInset) {
    final Widget? held = _mapWidget;
    if (held != null && bounds == _mapBounds && controlsInset == _mapInset) {
      return held;
    }
    _mapBounds = bounds;
    _mapInset = controlsInset;
    return _mapWidget = _Editor(
      target: widget.target,
      bounds: bounds,
      controlsInset: controlsInset,
    );
  }

  Widget _body(TrackEditorState editor) {
    switch (editor.step) {
      case TrackEditorStep.start:
      case TrackEditorStep.finish:
      case TrackEditorStep.sectors:
        return TrackEditorPrompt(
          key: const ValueKey<String>('prompt'),
          editor: editor,
          onNext: _controller.advance,
          onSameAsStart: _controller.advance,
          onPlaceFinish: _controller.armFinish,
          onDeleteSelected: _controller.deleteSelected,
          onDeselect: () => _controller.select(null),
        );
      case TrackEditorStep.details:
        return TrackEditorDetailsStep(
          key: const ValueKey<String>('details'),
          editor: editor,
          nameController: _name,
          layoutNameController: _layoutName,
          onNameChanged: _controller.setName,
          onLayoutNameChanged: _controller.setLayoutName,
          onTypeToggled: _controller.toggleType,
          onNext: _controller.advance,
        );
      case TrackEditorStep.review:
        return TrackEditorReviewStep(
          key: const ValueKey<String>('review'),
          editor: editor,
          onSave: _save,
        );
    }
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

/// The map, and what is drawn on it.
///
/// Watches the draft itself rather than being handed the editor's whole
/// state: naming a track must not redraw a circuit's worth of tiles.
class _Editor extends ConsumerWidget {
  const _Editor({
    required this.target,
    required this.bounds,
    required this.controlsInset,
  });

  final TrackEditorTarget target;
  final GeoBounds bounds;
  final EdgeInsets controlsInset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final MapTileSource tiles = ref.watch(mapTileSourceProvider);
    final TrackEditorController controller = ref.read(
      trackEditorControllerProvider(target).notifier,
    );
    final LayoutDraft draft = ref.watch(
      trackEditorControllerProvider(
        target,
      ).select((TrackEditorState state) => state.draft),
    );
    final bool canUndo = ref.watch(
      trackEditorControllerProvider(
        target,
      ).select((TrackEditorState state) => state.canUndo),
    );
    final bool placing = ref.watch(
      trackEditorControllerProvider(
        target,
      ).select((TrackEditorState state) => state.tool != null),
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
        // everything else to the map's own recogniser underneath — so placing
        // a mark and panning to find the next one stay the same gesture
        // surface. On a step that places nothing it claims neither, and the
        // map behaves exactly as it would with no editor on top of it.
        return TrackEditorOverlay(
          draft: draft,
          camera: camera,
          isInteractive: placing,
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
