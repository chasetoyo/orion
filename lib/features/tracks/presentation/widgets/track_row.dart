import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_track.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_card.dart';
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

    return Padding(
      // The gap between cards, and the page gutter. Owned by the row rather
      // than by the list so the three places that show these — the tab, the
      // search results, a track page — all keep the same rhythm.
      padding: const EdgeInsets.only(
        left: AppSpacing.gutter,
        right: AppSpacing.gutter,
        bottom: AppSpacing.sm,
      ),
      child: RlPressable(
        onPressed: onTap,
        scale: 0.99,
        highlightRadius: AppRadii.lg,
        semanticLabel: track.name,
        child: RlCard(
          // Tighter vertically than horizontally: these lists run to
          // hundreds of rows, and a card that breathes on all four sides
          // costs a whole row of the screen every three or four entries.
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              TrackLayoutTile(config: track.defaultConfig, size: 56),
              const SizedBox(width: AppSpacing.md),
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
