import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_score_chip.dart';
import '../application/sector_analysis.dart';
import '../application/session_analysis_controller.dart';
import 'widgets/analysis_reference_sheet.dart';
import 'widgets/sector_verdict_card.dart';

/// Per-sector coaching for one session: what each sector cost against a
/// reference, and the one change worth making in each.
///
/// The analysis is not run on open. Pulling a whole session's samples is the
/// eager fetch the sample endpoint exists to avoid, so it waits for the
/// driver to ask.
class SessionAnalysisScreen extends ConsumerWidget {
  const SessionAnalysisScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => SessionAnalysisScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SessionAnalysisState state =
        ref.watch(sessionAnalysisControllerProvider(sessionId)).valueOrNull ??
        const SessionAnalysisState();

    return RlScaffold(
      appBar: RlAppBar(title: strings.analysisTitle, showBackButton: true),
      body: _Body(sessionId: sessionId, state: state),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.sessionId, required this.state});

  final String sessionId;
  final SessionAnalysisState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final SessionAnalysisController controller = ref.read(
      sessionAnalysisControllerProvider(sessionId).notifier,
    );

    if (state.isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: Text(
            strings.analysisLoading(state.samplesFetched),
            style: context.typography.bodyMedium?.copyWith(
              color: context.palette.inkMuted,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final SessionAnalysis? analysis = state.analysis;
    if (analysis == null) {
      return _Intro(
        failure: state.failure?.describe(strings),
        // A finished run with nothing in it is a different message from one
        // that was never started, and neither is an error.
        hasRun: state.failure == null && state.samplesFetched > 0,
        onRun: controller.run,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxxl,
      ),
      children: <Widget>[
        _Header(sessionId: sessionId, analysis: analysis),
        if (analysis.isDerivedSectors) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          RlNotice(
            message: strings.analysisDerivedSectors,
            tone: RlNoticeTone.info,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        for (final SectorVerdict sector in analysis.sectors) ...<Widget>[
          SectorVerdictCard(sector: sector),
          const SizedBox(height: AppSpacing.md),
        ],
        const SizedBox(height: AppSpacing.sm),
        // Said once, at the bottom, rather than beside every braking figure:
        // a driver should know the provenance without being nagged by it.
        Text(
          strings.analysisInferredBraking,
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
      ],
    );
  }
}

/// The pre-run state, and the resting place for a failure.
class _Intro extends StatelessWidget {
  const _Intro({
    required this.failure,
    required this.hasRun,
    required this.onRun,
  });

  final String? failure;
  final bool hasRun;
  final Future<void> Function() onRun;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    if (hasRun) {
      return RlEmptyState(
        icon: Icons.insights_outlined,
        title: strings.analysisEmptyTitle,
        message: strings.analysisEmptyBody,
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              strings.analysisRunTitle,
              style: context.typography.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              strings.analysisRunBody,
              style: context.typography.bodyMedium?.copyWith(
                color: context.palette.inkMuted,
              ),
              textAlign: TextAlign.center,
            ),
            if (failure != null) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              RlNotice(message: failure!),
            ],
            const SizedBox(height: AppSpacing.xl),
            RlButton(label: strings.analysisRun, onPressed: onRun),
          ],
        ),
      ),
    );
  }
}

/// Which lap is being read, against what, and the total on the table.
class _Header extends ConsumerWidget {
  const _Header({required this.sessionId, required this.analysis});

  final String sessionId;
  final SessionAnalysis analysis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int delta = analysis.deltaMs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          delta <= 0
              ? strings.analysisTotalOnPace
              : strings.analysisTotalBehind(
                  LapTime.fromMilliseconds(
                    delta,
                  ).deltaLabel(const LapTime.zero()),
                ),
          style: AppTypography.numeric(
            size: 22,
            color: delta <= 0 ? palette.success : palette.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          strings.analysisSubjectLap(analysis.lapNumber),
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        RlListRow(
          label: strings.analysisChangeReference,
          value: analysis.referenceLapNumber == null
              ? strings.analysisReferenceBest
              : strings.analysisReferenceLap(analysis.referenceLapNumber!),
          onTap: () => showAnalysisReferenceSheet(
            context: context,
            sessionId: sessionId,
            lapNumbers: analysis.lapNumbers,
          ),
        ),
      ],
    );
  }
}

/// A sector's headline score, shared by the card and any future roll-up.
class SectorScoreChip extends StatelessWidget {
  const SectorScoreChip({required this.score, super.key});

  final double score;

  @override
  Widget build(BuildContext context) => RlScoreChip(score: score);
}
