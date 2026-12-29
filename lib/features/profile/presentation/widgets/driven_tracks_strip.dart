import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../tracks/presentation/track_detail_screen.dart';
import '../../../tracks/presentation/widgets/track_layout_mark.dart';
import '../../application/driver_history.dart';
import '../driven_tracks_screen.dart';

/// The driver's tracks as a row of cards that scrolls sideways, edge to edge.
class DrivenTracksStrip extends StatelessWidget {
  const DrivenTracksStrip({required this.history, super.key});

  /// Enough to scroll through. The full list is one tap away.
  static const int _maxCards = 10;

  final DriverHistory history;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: RlSectionHeader(
                  label: strings.profileTracksSection(
                    history.tracks.length,
                    history.layoutCount,
                  ),
                ),
              ),
              RlPressable(
                onPressed: () =>
                    Navigator.of(context).push(DrivenTracksScreen.route()),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.sm + AppSpacing.xxs,
                  ),
                  child: Text(
                    strings.profileSeeAll,
                    style: context.typography.labelMedium?.copyWith(
                      color: context.palette.accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: Row(
            children: <Widget>[
              for (final (int i, DrivenTrack track)
                  in history.tracks.take(_maxCards).indexed) ...<Widget>[
                if (i > 0) const SizedBox(width: AppSpacing.md),
                _TrackCard(track: track),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.track});

  static const double _width = 182;
  static const double _padding = AppSpacing.md + AppSpacing.xxs;

  final DrivenTrack track;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlPressable(
      onPressed: () =>
          Navigator.of(context).push(TrackDetailScreen.route(track.track.id)),
      child: Container(
        width: _width,
        padding: const EdgeInsets.all(_padding),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TrackLayoutMark(
              config: track.layouts.first.config,
              size: _width - _padding * 2,
              height: 84,
              strokeWidth: 2.4,
              padding: AppSpacing.xs,
              color: palette.accent,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              track.track.name,
              style: context.typography.titleMedium?.copyWith(fontSize: 15),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              context.strings.profileSessionCount(track.sessionCount),
              style: context.typography.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
