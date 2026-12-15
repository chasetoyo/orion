import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/session_insights_providers.dart';

/// The top few segments where the driver is leaving time, inline on the
/// summary.
///
/// **Ranked in seconds, deliberately** — the mirror of the corner ranking,
/// which is in mph. A segment is a stretch of track, and the only thing to say
/// about a stretch is how long it took; a corner is a thing you do, and there
/// the instruction is a speed.
///
/// Empty is a normal outcome and reads as *not available at this track*. Most
/// seeded layouts carry neither split lines nor corners, so this is the state
/// most sessions are in today, and it must not look like a failure.
class OpportunitiesSection extends ConsumerWidget {
  const OpportunitiesSection({
    required this.sessionId,
    this.limit = 3,
    this.onSeeAll,
    super.key,
  });

  final String sessionId;

  /// How many rows to show inline. The summary shows three — enough to name
  /// where the lap is being lost without becoming the segment table itself.
  final int limit;

  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ApiSessionOpportunities> opportunities = ref.watch(
      sessionOpportunitiesProvider(sessionId),
    );

    return opportunities.when(
      // Nothing at all while it loads. This sits under a summary that has
      // already rendered, and a spinner in the middle of it would suggest the
      // page was still arriving when only one section is.
      loading: () => const SizedBox.shrink(),
      // A failure here is a failure of one section. The summary above it is
      // real and cached, so the section removes itself rather than putting an
      // error over a screen that otherwise loaded.
      error: (Object error, StackTrace _) => const SizedBox.shrink(),
      data: (ApiSessionOpportunities value) =>
          _Loaded(value: value, limit: limit, onSeeAll: onSeeAll),
    );
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({
    required this.value,
    required this.limit,
    required this.onSeeAll,
  });

  final ApiSessionOpportunities value;
  final int limit;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RlSectionHeader(label: strings.opportunitiesSection),
        if (value.isEmpty)
          Text(
            strings.opportunitiesEmptyBody,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          )
        else ...<Widget>[
          for (final ApiSegmentOpportunity opportunity
              in value.opportunities.take(limit))
            OpportunityRow(opportunity: opportunity, onTap: onSeeAll),
          // Where the division came from changes what a segment *is*, so a
          // derived one says so once, under the list, rather than beside every
          // row.
          if (value.segmentSource == SegmentSource.corners) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              strings.opportunitiesSourceCorners,
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkFaint,
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// One segment, with the time available in it and the laps that back the
/// claim.
class OpportunityRow extends StatelessWidget {
  const OpportunityRow({required this.opportunity, this.onTap, super.key});

  final ApiSegmentOpportunity opportunity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String seconds = (opportunity.lossMs / 1000).toStringAsFixed(2);

    final Widget content = Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl + 2)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  // Segment indices are zero-based on the wire; a driver
                  // counts from one.
                  strings.opportunitiesSegment(opportunity.segmentIndex + 1),
                  style: context.typography.bodyLarge?.copyWith(
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  opportunity.bestLapNumber == null
                      ? strings.opportunitiesBacking(opportunity.lapCount)
                      : '${strings.opportunitiesBestOnLap(opportunity.bestLapNumber!)} · '
                            '${strings.opportunitiesBacking(opportunity.lapCount)}',
                  style: context.typography.bodySmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            strings.opportunitiesAvailable(seconds),
            style: AppTypography.numeric(size: 17, color: palette.danger),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      semanticLabel: strings.opportunitiesSegment(opportunity.segmentIndex + 1),
      child: content,
    );
  }
}
