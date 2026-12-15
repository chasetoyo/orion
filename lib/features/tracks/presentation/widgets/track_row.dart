import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_track.dart';
import '../../../../services/database/stored_track.dart';
import '../../../../widgets/rl_glyph.dart';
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
        padding: const EdgeInsets.only(left: AppSpacing.page),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.hairline)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              0,
              AppSpacing.md,
              AppSpacing.page,
              AppSpacing.md,
            ),
            child: Row(
              children: <Widget>[
                TrackLayoutMark(
                  config: track.defaultConfig,
                  size: 64,
                  height: 44,
                  strokeWidth: 2.2,
                  padding: AppSpacing.xs,
                  color: palette.inkMuted,
                ),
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
                        _subtitle(track, strings),
                        style: context.typography.bodySmall?.copyWith(
                          color: palette.inkMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                RlGlyph(
                  RlGlyphs.chevronRight,
                  size: 16,
                  color: palette.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _subtitle(StoredTrack track, AppStrings strings) {
    final Distance? distance = listing.distance;
    return _join(track, strings, distance);
  }

  String _join(StoredTrack track, AppStrings strings, Distance? distance) {
    final List<String> parts = <String>[
      for (final TrackType type in track.allTypes) type.label(strings),
      if (track.configs.isNotEmpty)
        strings.tracksConfigCount(track.configs.length),
      if (distance != null)
        strings.tracksDistanceAway(distance.awayLabel(units, strings)),
    ];
    return parts.join(' · ');
  }
}
