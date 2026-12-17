import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/session_insights_providers.dart';
import '../session_segments_screen.dart';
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
  static const double _glyph = 22;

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
        // The gap above belongs to the section, so a summary without
        // coaching ends on the card before it rather than on empty space.
        const SizedBox(height: AppSpacing.xxl),
        SummarySectionHeader(
          title: context.strings.summaryCoaching,
          actionLabel: context.strings.summarySeeAll,
          onAction: open,
        ),
        Row(
          children: <Widget>[
            RlGlyph(RlGlyphs.sparkle, size: _glyph, color: palette.accent),
            const SizedBox(width: AppSpacing.sm + AppSpacing.xxs),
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
            left: _glyph + AppSpacing.sm + AppSpacing.xxs,
            top: AppSpacing.xs,
            bottom: AppSpacing.md + AppSpacing.xxs,
          ),
          child: Text(
            context.strings.summaryCoachingBasis,
            style: context.typography.bodyMedium?.copyWith(
              fontSize: 14,
              color: palette.inkMuted,
            ),
          ),
        ),
        for (final ApiSegmentOpportunity opportunity
            in value.opportunities.take(_shown))
          _CoachingCard(opportunity: opportunity, onTap: open),
      ],
    );
  }
}

/// One segment as a card: its name and the time on offer on the first line,
/// what backs the claim on the second. Spaced as the design has it, where the
/// shared [OpportunityRow] packs both into a single line.
class _CoachingCard extends StatelessWidget {
  const _CoachingCard({required this.opportunity, required this.onTap});

  final ApiSegmentOpportunity opportunity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;
    final String name = strings.opportunitiesSegment(
      opportunity.segmentIndex + 1,
    );
    final int? bestLap = opportunity.bestLapNumber;
    final String backing = bestLap == null
        ? strings.summaryCoachingBacking(opportunity.lapCount)
        : strings.summaryCoachingBestOnLap(bestLap, opportunity.lapCount);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + AppSpacing.xxs),
      child: RlPressable(
        onPressed: onTap,
        scale: 0.99,
        semanticLabel: name,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        name,
                        style: context.typography.bodyMedium?.copyWith(
                          fontSize: 14,
                          color: palette.inkMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      strings.summaryCoachingGap(
                        (opportunity.lossMs / 1000).toStringAsFixed(2),
                      ),
                      style: AppTypography.numeric(
                        size: 17,
                        color: palette.danger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
                Text(backing, style: context.typography.bodyLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
