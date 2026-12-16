import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../application/session_insights_providers.dart';
import '../session_segments_screen.dart';
import 'opportunities_section.dart';
import 'summary_section_header.dart';

/// Coaching on the summary: the total time on offer and the two segments
/// holding most of it.
///
/// Absent while loading, on failure and when the layout has no segments. The
/// page above it is complete without it, and an explanation of why a section is
/// missing is more text than the page needs.
class CoachingTeaser extends ConsumerWidget {
  const CoachingTeaser({required this.sessionId, super.key});

  final String sessionId;

  static const int _shown = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ApiSessionOpportunities? value = ref
        .watch(sessionOpportunitiesProvider(sessionId))
        .valueOrNull;
    if (value == null || value.isEmpty) return const SizedBox.shrink();

    final AppPalette palette = context.palette;
    final int lossMs = value.opportunities.fold<int>(
      0,
      (int sum, ApiSegmentOpportunity o) => sum + o.lossMs,
    );
    void open() =>
        Navigator.of(context).push(SessionSegmentsScreen.route(sessionId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SummarySectionHeader(
          title: context.strings.summaryCoaching,
          actionLabel: context.strings.summaryCoachingSeeAll,
          onAction: open,
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: <Widget>[
            RlGlyph(RlGlyphs.trend, size: 22, color: palette.accent),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                context.strings.summaryCoachingHeadline(
                  (lossMs / 1000).toStringAsFixed(2),
                ),
                style: AppTypography.numeric(
                  size: 20,
                  color: palette.ink,
                ).copyWith(letterSpacing: -0.4),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(
            left: 22 + AppSpacing.sm,
            top: AppSpacing.xs,
            bottom: AppSpacing.md,
          ),
          child: Text(
            context.strings.summaryCoachingBasis,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ),
        for (final ApiSegmentOpportunity opportunity
            in value.opportunities.take(_shown))
          OpportunityRow(opportunity: opportunity, onTap: open),
      ],
    );
  }
}
