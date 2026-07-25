import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../core/units/measurements.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_track.dart';
import '../../../services/database/stored_track.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_chip.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../settings/application/units_controller.dart';
import '../application/track_filters.dart';
import '../application/tracks_providers.dart';
import 'widgets/track_layout_mark.dart';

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

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      itemCount: track.configs.length,
      separatorBuilder: (BuildContext context, int _) => Divider(
        height: 1,
        indent: AppSpacing.gutter,
        endIndent: AppSpacing.gutter,
        color: palette.hairline,
      ),
      itemBuilder: (BuildContext context, int index) => _ConfigRow(
        config: track.configs[index],
        units: units,
      ),
    );
  }
}

class _ConfigRow extends StatelessWidget {
  const _ConfigRow({required this.config, required this.units});

  final StoredTrackConfig config;
  final UnitSystem units;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    // Not an RlPressable: selecting a layout would start a session, which
    // doesn't exist yet. A row that looks tappable and isn't is worse than a
    // row that plainly isn't.
    return Semantics(
      label: config.name,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            TrackLayoutMark(config: config, size: 44),
            const SizedBox(width: AppSpacing.lg),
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
                  if (config.length case final Distance length) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      length.lengthLabel(units, strings),
                      style: context.typography.bodySmall?.copyWith(
                        color: palette.inkFaint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
