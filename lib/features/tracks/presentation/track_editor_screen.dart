import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/geo_bounds.dart';
import '../../../core/units/geo_point.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/links/link_providers.dart';
import '../../../services/location/location_providers.dart';
import '../../../services/maps/map_providers.dart';
import '../../../services/maps/map_tile_source.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_chip.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_map.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_text_field.dart';
import '../application/layout_draft.dart';
import '../application/location_access_controller.dart';
import '../application/track_editor_controller.dart';
import 'widgets/track_editor_overlay.dart';

/// Drawing a track that isn't in the catalog.
///
/// The catalog is 295 seeded circuits, all American, and a driver at an
/// airfield sprint or a car park autocross is not in it. Rather than wait for
/// the catalog to grow, they can place their own start line and drive it the
/// same afternoon.
///
/// Placed on a map rather than driven. Driving it and deriving the geometry is
/// the better answer for a real circuit and is what `cmd/derive-geometry` does
/// server-side once sessions exist — but it needs sessions, and a driver
/// standing in the paddock before their first run has none. Tapping a map
/// needs nothing but the map.
class TrackEditorScreen extends ConsumerStatefulWidget {
  const TrackEditorScreen({super.key});

  static Route<String?> route() =>
      MaterialPageRoute<String?>(builder: (_) => const TrackEditorScreen());

  @override
  ConsumerState<TrackEditorScreen> createState() => _TrackEditorScreenState();
}

class _TrackEditorScreenState extends ConsumerState<TrackEditorScreen> {
  /// How much ground to frame when there is nothing placed yet. A club circuit
  /// fits inside this; anything bigger takes one pinch, which beats opening
  /// zoomed past the whole venue.
  static const Distance _venueRadius = Distance.fromKilometres(1);

  Future<void> _confirmLeave() async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);
    final TrackDraft draft = ref.read(trackEditorControllerProvider).draft;

    // Nothing drawn and nothing typed is not a decision worth interrupting.
    if (draft.allPoints.isEmpty && draft.name.trim().isEmpty) {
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

  Future<void> _publish() async {
    final NavigatorState navigator = Navigator.of(context);
    final String? trackId = await ref
        .read(trackEditorControllerProvider.notifier)
        .publish();
    // A failure is reported inline by the notice, driven by state.
    if (trackId != null) navigator.pop(trackId);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final TrackEditorState editor = ref.watch(trackEditorControllerProvider);
    final GeoPoint? here = ref.watch(currentPositionProvider).valueOrNull;

    // Framed on what has been placed, falling back to where the driver is.
    // Neither means there is no map to draw on, which is its own screen.
    final GeoBounds? bounds =
        GeoBounds.fromPoints(editor.draft.allPoints) ??
        (here == null ? null : GeoBounds.around(here, _venueRadius));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _confirmLeave();
      },
      child: RlScaffold(
        appBar: RlAppBar(
          title: strings.trackEditorTitle,
          showBackButton: true,
          onBack: _confirmLeave,
        ),
        body: bounds == null
            ? const _NeedsLocation()
            : _Editor(draft: editor.draft, bounds: bounds),
        bottomBar: _Controls(editor: editor, onPublish: _publish),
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
  const _Editor({required this.draft, required this.bounds});

  final TrackDraft draft;
  final GeoBounds bounds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final MapTileSource tiles = ref.watch(mapTileSourceProvider);

    return RlMap(
      tiles: tiles,
      bounds: bounds,
      attribution: strings.mapAttribution,
      attributionSemanticLabel: strings.mapAttributionSemantics,
      recentreSemanticLabel: strings.mapRecentre,
      onAttributionTap: () =>
          ref.read(linkServiceProvider).open(tiles.copyright),
      overlayBuilder: (BuildContext context, MapCamera camera) {
        // A tap detector and nothing else: it claims taps, and leaves drags
        // and pinches to the map's own recogniser underneath, so placing a
        // mark and panning to find the next one are the same gesture surface.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (TapUpDetails details) => ref
              .read(trackEditorControllerProvider.notifier)
              .placeAt(camera.toGeo(details.localPosition)),
          child: TrackEditorOverlay(draft: draft, camera: camera),
        );
      },
    );
  }
}

/// The name fields, the tool picker and what to do next.
class _Controls extends ConsumerStatefulWidget {
  const _Controls({required this.editor, required this.onPublish});

  final TrackEditorState editor;
  final VoidCallback onPublish;

  @override
  ConsumerState<_Controls> createState() => _ControlsState();
}

class _ControlsState extends ConsumerState<_Controls> {
  // Owned here rather than rebuilt from the draft each frame: a field fed a
  // fresh controller on every keystroke loses the cursor to the end of the
  // line, which is unusable for correcting a typo mid-word.
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TrackEditorController controller = ref.read(
      trackEditorControllerProvider.notifier,
    );
    final TrackEditorState editor = widget.editor;
    final TrackDraft draft = editor.draft;

    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(top: BorderSide(color: palette.hairline)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (editor.failure != null) ...<Widget>[
                RlNotice(message: strings.trackEditorPublishFailed),
                const SizedBox(height: AppSpacing.md),
              ],

              RlTextField(
                label: strings.trackEditorNameLabel,
                hint: strings.trackEditorNameHint,
                controller: _name,
                onChanged: controller.setName,
              ),
              const SizedBox(height: AppSpacing.md),

              Row(
                children: <Widget>[
                  // Finish tool is included in the enum but kept out of the UI
                  // until C7 adds localizable strings and C10 rebuilds this screen.
                  for (final TrackEditorTool tool in const <TrackEditorTool>[
                    TrackEditorTool.start,
                    TrackEditorTool.sectors,
                    TrackEditorTool.corners,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: RlChip(
                        label: _toolLabel(strings, tool),
                        selected: draft.tool == tool,
                        onTap: () => controller.setTool(tool),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              Text(
                _hint(strings, draft),
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              Row(
                children: <Widget>[
                  Expanded(
                    child: RlButton(
                      label: strings.trackEditorUndo,
                      variant: RlButtonVariant.secondary,
                      onPressed: _canUndo(draft) ? controller.undo : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: RlButton(
                      label: strings.trackEditorPublish,
                      isBusy: editor.isPublishing,
                      // Disabled rather than hidden, with the reason under it:
                      // a button that appears once you have done the right
                      // thing gives no clue what the right thing was.
                      onPressed: draft.canPublish ? widget.onPublish : null,
                    ),
                  ),
                ],
              ),

              if (!draft.canPublish) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  strings.trackEditorNeedsStart,
                  style: context.typography.labelSmall?.copyWith(
                    color: palette.inkFaint,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static bool _canUndo(TrackDraft draft) {
    if (draft.pendingPost != null) return true;
    return switch (draft.tool) {
      TrackEditorTool.start => draft.startLine != null,
      TrackEditorTool.finish => throw AssertionError(
        'Finish tool not yet in UI',
      ),
      TrackEditorTool.corners => draft.corners.isNotEmpty,
      TrackEditorTool.sectors => draft.splitLines.isNotEmpty,
    };
  }

  static String _toolLabel(AppStrings strings, TrackEditorTool tool) =>
      switch (tool) {
        TrackEditorTool.start => strings.trackEditorToolStart,
        TrackEditorTool.finish => throw AssertionError(
          'Finish tool not yet in UI',
        ),
        TrackEditorTool.corners => strings.trackEditorToolCorners,
        TrackEditorTool.sectors => strings.trackEditorToolSectors,
      };

  /// What the next tap will do, which changes mid-line — the whole reason a
  /// two-tap gesture needs saying out loud.
  static String _hint(AppStrings strings, TrackDraft draft) {
    switch (draft.tool) {
      case TrackEditorTool.start:
        if (draft.pendingPost != null) {
          return strings.trackEditorHintStartSecond;
        }
        return draft.startLine == null
            ? strings.trackEditorHintStartFirst
            : strings.trackEditorHintStartDone;
      case TrackEditorTool.finish:
        throw AssertionError('Finish tool not yet in UI');
      case TrackEditorTool.corners:
        return draft.corners.isEmpty
            ? strings.trackEditorHintCorners
            : strings.trackEditorCornerCount(draft.corners.length);
      case TrackEditorTool.sectors:
        if (draft.pendingPost != null) {
          return strings.trackEditorHintSectorSecond;
        }
        return draft.splitLines.isEmpty
            ? strings.trackEditorHintSectorFirst
            : strings.trackEditorSectorCount(draft.splitLines.length);
    }
  }
}
