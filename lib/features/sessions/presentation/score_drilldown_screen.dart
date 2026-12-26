import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/score_display.dart';
import '../application/score_facts.dart';
import '../application/score_notes.dart';
import '../application/sessions_providers.dart';
import 'score_drilldowns/consistency_drilldown.dart';
import 'score_drilldowns/control_drilldown.dart';
import 'score_drilldowns/drilldown_parts.dart';
import 'score_drilldowns/execution_drilldown.dart';
import 'score_drilldowns/improvement_drilldown.dart';
import 'score_drilldowns/pace_drilldown.dart';
import 'widgets/session_title.dart';

/// One of the four sub-scores, opened up: the figure, the chart it was
/// measured from, and a paragraph on what it measures.
///
/// **One screen for all four**, chosen by [score]. The bodies differ in what
/// they draw, not in how the page is laid out, so the header, the headline and
/// the missing-score path are written once.
class ScoreDrilldownScreen extends ConsumerWidget {
  const ScoreDrilldownScreen({
    required this.sessionId,
    required this.score,
    super.key,
  });

  static Route<void> route(String sessionId, SessionScore score) {
    return MaterialPageRoute<void>(
      builder: (_) => ScoreDrilldownScreen(sessionId: sessionId, score: score),
    );
  }

  final String sessionId;

  /// A sub-score. [SessionScore.overall] has its own screen — the score list.
  final SessionScore score;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<StoredSession?> session = ref.watch(
      sessionByIdProvider(sessionId),
    );
    final StoredSession? value = session.valueOrNull;
    final StoredSessionSummary? summary = value?.summary;

    return RlScaffold(
      appBar: RlAppBar(
        title: ScoreDisplay.label(score, strings),
        eyebrow: value == null ? null : sessionTitle(value, strings),
        showBackButton: true,
      ),
      body: switch (summary) {
        _ when session.isLoading => const SizedBox.shrink(),
        null => RlEmptyState(
          icon: Icons.hourglass_top_rounded,
          title: strings.sessionSummaryScoringTitle,
          message: strings.sessionSummaryScoringBody,
        ),
        final StoredSessionSummary summary => _Body(
          sessionId: sessionId,
          session: value!,
          summary: summary,
          score: score,
        ),
      },
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.sessionId,
    required this.session,
    required this.summary,
    required this.score,
  });

  final String sessionId;
  final StoredSession session;
  final StoredSessionSummary summary;
  final SessionScore score;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ScoreFacts facts = ScoreFacts.of(
      ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
          const <StoredLap>[],
    );
    final double? value = summary.score(score);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.xl,
        AppSpacing.page,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        DrilldownHeadline(
          value: value,
          lowConfidence: summary.isLowConfidence,
          caption: value == null
              ? ScoreDisplay.explainOrDefault(
                  score,
                  summary.scoreReasons,
                  strings,
                )
              : ScoreNotes.of(strings, score, summary, facts),
        ),
        // A missing score keeps the page — the sentence above says what would
        // make it appear — but draws no chart, because every chart here is
        // the evidence for a figure that doesn't exist.
        if (value != null)
          switch (score) {
            SessionScore.pace => PaceDrilldown(
              session: session,
              summary: summary,
            ),
            SessionScore.consistency => ConsistencyDrilldown(
              sessionId: sessionId,
              summary: summary,
              facts: facts,
            ),
            SessionScore.execution => ExecutionDrilldown(
              sessionId: sessionId,
              summary: summary,
              facts: facts,
            ),
            SessionScore.improvement => ImprovementDrilldown(
              facts: facts,
              score: value,
            ),
            SessionScore.control => ControlDrilldown(
              sessionId: sessionId,
              summary: summary,
            ),
            SessionScore.overall => const SizedBox.shrink(),
          },
        // Control names its two halves above, which says the same thing.
        if (score != SessionScore.control) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          Text(
            ScoreDisplay.infoBody(score, strings),
            style: context.typography.bodyMedium?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
        ],
      ],
    );
  }
}
