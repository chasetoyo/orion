import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/api/models/track_geometry.dart';
import '../../../services/database/stored_track.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_chip.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_icon_button.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_swipe_action.dart';
import '../../lap_timer/application/selected_track_controller.dart';
import '../../settings/application/units_controller.dart';
import '../application/track_editor_target.dart';
import '../application/track_filters.dart';
import '../application/track_removal_controller.dart';
import '../application/tracks_providers.dart';
import 'track_editor_details_screen.dart';
import 'track_editor_screen.dart';
import 'track_map_screen.dart';
import 'widgets/track_layout_mark.dart';
import 'widgets/track_sessions_section.dart';

/// A track's layouts.
///
/// Same row structure as the list it came from — drawn layout on the left —
/// but the trailing detail is the layout's length rather than how far away it
/// is, since every layout here is at the same place.
class TrackDetailScreen extends ConsumerWidget {
  const TrackDetailScreen({required this.trackId, super.key});

  static Route<void> route(String trackId) {
    return MaterialPageRoute<void>(
      builder: (_) => TrackDetailScreen(trackId: trackId),
    );
  }

  final String trackId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final UnitSystem units = ref.watch(unitsProvider);
    final AsyncValue<StoredTrack?> track = ref.watch(
      trackByIdProvider(trackId),
    );
    final StoredTrack? value = track.valueOrNull;

    return RlScaffold(
      appBar: RlAppBar(
        title: value?.name ?? strings.tracksTitle,
        eyebrow: value == null ? null : _eyebrow(value, strings),
        showBackButton: true,
        actions: <Widget>[
          // Only a track this driver created: the server refuses the rest, and
          // an action that always fails is worse than no action.
          if (value != null && value.isMine) ...<Widget>[
            RlIconButton.plain(
              icon: const Icon(Icons.edit_outlined),
              semanticLabel: strings.trackEditTrackAction,
              onPressed: () => Navigator.of(
                context,
              ).push(TrackEditorDetailsScreen.route(EditTrack(trackId))),
            ),
            _DeleteTrackButton(trackId: trackId),
          ],
        ],
      ),
      body: switch (track) {
        AsyncLoading<StoredTrack?>() => const SizedBox.shrink(),
        AsyncError<StoredTrack?>() => RlEmptyState(
          icon: Icons.map_outlined,
          title: strings.errorTitle,
          message: strings.errorUnknown,
        ),
        _ when value == null => RlEmptyState(
          icon: Icons.map_outlined,
          title: strings.errorNotFound,
          message: strings.tracksEmptyBody,
        ),
        _ => _Layouts(track: value, units: units),
      },
    );
  }

  String _eyebrow(StoredTrack track, AppStrings strings) {
    return <String>[
      if (track.country != null) track.country!,
      for (final TrackType type in track.allTypes) type.label(strings),
    ].join(' · ');
  }
}

class _Layouts extends StatelessWidget {
  const _Layouts({required this.track, required this.units});

  final StoredTrack track;
  final UnitSystem units;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    if (track.configs.isEmpty) {
      return RlEmptyState(
        icon: Icons.route_outlined,
        title: strings.trackConfigsEmptyTitle,
        message: strings.trackConfigsEmptyBody,
      );
    }

    // One list rather than a scroll view per section: the layouts and the
    // session history scroll together, because on a circuit with several
    // layouts the sessions would otherwise be stranded below a nested
    // scrollable nobody finds.
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      children: <Widget>[
        for (int i = 0; i < track.configs.length; i++) ...<Widget>[
          if (i > 0)
            Divider(
              height: 1,
              indent: AppSpacing.gutter,
              endIndent: AppSpacing.gutter,
              color: palette.hairline,
            ),
          _ConfigRow(track: track, config: track.configs[i], units: units),
        ],
        // Offered on every track, seeded circuits included: a driver running a
        // layout the catalog does not carry has to be able to add it.
        _AddLayoutRow(trackId: track.id),
        TrackSessionsSection(trackId: track.id),
      ],
    );
  }
}

class _ConfigRow extends ConsumerWidget {
  const _ConfigRow({
    required this.track,
    required this.config,
    required this.units,
  });

  final StoredTrack track;
  final StoredTrackConfig config;
  final UnitSystem units;

  /// Opens the layout on the map, which is where it gets picked.
  ///
  /// Selecting straight from this row was one tap and no information: the
  /// drawn outline says what shape a circuit is, never where it is or which
  /// way round it runs. The map answers both, and carries the decision.
  void _preview(BuildContext context) {
    Navigator.of(context).push(
      TrackMapScreen.route(
        trackId: track.id,
        config: config,
        trackName: track.name,
        centre: track.center,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final bool isSelected =
        ref.watch(selectedTrackConfigIdProvider) == config.id;

    final Widget row = RlPressable(
      onPressed: () => _preview(context),
      scale: 0.99,
      semanticLabel: strings.trackMapOpenSemantics(config.name),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            // Bigger than a list row's, and in its own well: this row is where
            // a layout is chosen, so the shape is the thing being read rather
            // than a marker beside a name.
            TrackLayoutTile(config: config, size: 64),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          config.name,
                          style: context.typography.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (config.isDefault) ...<Widget>[
                        const SizedBox(width: AppSpacing.sm),
                        RlChip.static(label: strings.trackConfigDefault),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _subtitle(strings),
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected) ...<Widget>[
              const SizedBox(width: AppSpacing.md),
              Icon(Icons.check_rounded, size: 18, color: palette.accent),
            ],
            const SizedBox(width: AppSpacing.sm),
            // The row leads somewhere now rather than committing on the spot,
            // and it has to say so before it is tapped.
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.inkFaint,
            ),
          ],
        ),
      ),
    );

    // Swipe reveals one destructive action in one direction, so editing does
    // not go here — it lives on the map screen this row opens, which shows the
    // driver what they would be changing.
    if (!config.isMine) return row;
    return RlSwipeAction(
      actionLabel: strings.trackDeleteLayoutTitle,
      onTriggered: () => _confirmDelete(context, ref),
      child: row,
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await RlSheet.confirm(
      context: context,
      icon: Icons.delete_outline,
      title: strings.trackDeleteLayoutTitle,
      message: strings.trackDeleteLayoutBody,
      confirmLabel: strings.trackDeleteTrackConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;
    await ref
        .read(trackRemovalControllerProvider.notifier)
        .removeConfig(track.id, config.id);
  }

  /// Length, plus a warning when this layout has no start line — picking it
  /// is allowed, but nothing will ever trigger the timer, and saying so here
  /// beats letting the driver find out on the grid.
  String _subtitle(AppStrings strings) {
    final Distance? length = config.length;
    final bool timeable =
        TrackGeometry.parseSegment(config.startLine ?? config.finishLine) !=
        null;

    return <String>[
      if (length != null) length.lengthLabel(units, strings),
      if (!timeable) strings.lapTimerNoStartLine,
    ].join(' · ');
  }
}

/// Deleting the whole track, with the confirmation and the failure notice it
/// needs. Its own widget so the app bar stays a list of actions.
class _DeleteTrackButton extends ConsumerWidget {
  const _DeleteTrackButton({required this.trackId});

  final String trackId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = context.strings;
    final NavigatorState navigator = Navigator.of(context);

    final bool? confirmed = await RlSheet.confirm(
      context: context,
      icon: Icons.delete_outlined,
      title: strings.trackDeleteTrackTitle,
      message: strings.trackDeleteTrackBody,
      confirmLabel: strings.trackDeleteTrackConfirm,
      cancelLabel: strings.actionCancel,
      isDestructive: true,
    );
    if (confirmed != true) return;

    final bool removed = await ref
        .read(trackRemovalControllerProvider.notifier)
        .removeTrack(trackId);
    // A failure is reported inline by the notice below the app bar.
    if (removed) navigator.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;

    return RlIconButton.plain(
      icon: const Icon(Icons.delete_outline_rounded),
      semanticLabel: strings.trackDeleteTrackAction,
      onPressed: () => _delete(context, ref),
    );
  }
}

/// The last row of the layouts list.
class _AddLayoutRow extends ConsumerWidget {
  const _AddLayoutRow({required this.trackId});

  final String trackId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final AppFailure? failure = ref.watch(trackRemovalControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (failure != null)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutter,
              vertical: AppSpacing.sm,
            ),
            child: RlNotice(message: strings.trackDeleteLayoutFailed),
          ),
        RlPressable(
          onPressed: () => Navigator.of(
            context,
          ).push(TrackEditorScreen.route(NewConfig(trackId))),
          scale: 0.99,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutter,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.add_rounded, size: 20, color: palette.accent),
                const SizedBox(width: AppSpacing.md),
                Text(
                  strings.trackAddLayoutAction,
                  style: context.typography.titleMedium?.copyWith(
                    color: palette.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
