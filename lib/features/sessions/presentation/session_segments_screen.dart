import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_card.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/session_insights_providers.dart';
import 'widgets/opportunities_section.dart';
import 'widgets/segment_matrix.dart';
import 'widgets/summary_section_header.dart';

/// The full ranking, and the lap × segment matrix behind it.
///
/// Reached from the summary's top-three list, which is the same data cut to
/// the three rows worth reading without leaving the page.
///
/// Empty here is not a failure. Most seeded layouts carry neither split lines
/// nor corners, so there is nothing to divide the lap into — the screen says
/// exactly that, and says it about the *track*, not about the recording.
class SessionSegmentsScreen extends ConsumerWidget {
  const SessionSegmentsScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionSegmentsScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<ApiSessionOpportunities> opportunities = ref.watch(
      sessionOpportunitiesProvider(sessionId),
    );
    final AsyncValue<ApiSessionSegments> segments = ref.watch(
      sessionSegmentsProvider(sessionId),
    );

    return RlScaffold(
      appBar: RlAppBar(title: strings.segmentsTitle, showBackButton: true),
      body: opportunities.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => RlEmptyState(
          glyph: RlGlyphs.cloudOff,
          title: strings.errorTitle,
          message: error is AppFailure
              ? error.describe(strings)
              : strings.errorUnknown,
        ),
        data: (ApiSessionOpportunities value) => value.isEmpty
            ? RlEmptyState(
                glyph: RlGlyphs.trend,
                title: strings.segmentsEmptyTitle,
                message: strings.segmentsEmptyBody,
              )
            : _Body(opportunities: value, segments: segments.valueOrNull),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.opportunities, required this.segments});

  final ApiSessionOpportunities opportunities;
  final ApiSessionSegments? segments;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        AppSpacing.xxxl,
      ),
      children: <Widget>[
        RlCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (opportunities.theoreticalBestMs
                  case final int theoretical) ...<Widget>[
                Text(
                  strings.sessionSummaryOptimalLap,
                  style: context.typography.bodyMedium?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  LapTime.fromMilliseconds(theoretical).label,
                  style: AppTypography.numeric(
                    size: 28,
                    weight: FontWeight.w800,
                    color: palette.best,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(
                strings.opportunitiesBacking(opportunities.cleanLapCount),
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        SummarySectionHeader(title: strings.opportunitiesSection),
        const SizedBox(height: AppSpacing.sm),
        for (final ApiSegmentOpportunity opportunity
            in opportunities.opportunities)
          OpportunityRow(opportunity: opportunity, showBacking: false),
        // The matrix arrives on its own request and is the supporting detail,
        // not the point — the ranking above already answers "where". It shows
        // up when it lands rather than holding the ranking behind a spinner.
        if (segments case final ApiSessionSegments matrix)
          if (!matrix.isEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xl),
            SummarySectionHeader(title: strings.segmentsTitle),
            const SizedBox(height: AppSpacing.sm),
            RlCard(child: SegmentMatrix(segments: matrix)),
          ],
      ],
    );
  }
}
