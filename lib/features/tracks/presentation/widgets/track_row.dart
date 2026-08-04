import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_track.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/track_filters.dart';
import '../../application/track_listing.dart';
import 'track_layout_mark.dart';

/// One circuit in the list: drawn layout, name, where it is, how far away.
class TrackRow extends StatelessWidget {
  const TrackRow({
    required this.listing,
    required this.units,
    required this.onTap,
    super.key,
  });

  final TrackListing listing;
  final UnitSystem units;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final StoredTrack track = listing.track;

    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      semanticLabel: track.name,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            TrackLayoutMark(config: track.defaultConfig, size: 60),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.name,
                    style: context.typography.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    // Country and type stand in for city, which the backend
                    // does not store.
                    _subtitle(track, strings),
                    style: context.typography.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (listing.distance case final Distance distance) ...<Widget>[
              const SizedBox(width: AppSpacing.md),
              Text(
                distance.awayLabel(units, strings),
                style: context.typography.labelMedium?.copyWith(
                  color: palette.inkFaint,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _subtitle(StoredTrack track, AppStrings strings) {
    final List<String> parts = <String>[
      if (track.country != null) track.country!,
      for (final TrackType type in track.allTypes) type.label(strings),
    ];
    return parts.join(' · ');
  }
}
