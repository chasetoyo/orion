import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/sector_analysis.dart';
import '../application/session_analysis_providers.dart';
import 'widgets/analysis_reference_sheet.dart';
import 'widgets/sector_loss_map.dart';
import 'widgets/sector_verdict_card.dart';

/// Per-sector coaching for one session: what each sector of the quickest lap
/// cost, and the one change worth making there.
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

    return RlScaffold(
      appBar: RlAppBar(title: strings.analysisTitle, showBackButton: true),
      body: ref
          .watch(sessionAnalysisProvider(sessionId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (Object error, StackTrace _) => RlEmptyState(
              glyph: RlGlyphs.cloudOff,
              title: strings.errorTitle,
              message: error is AppFailure
                  ? error.describe(strings)
                  : strings.errorUnknown,
            ),
            data: (SessionAnalysis? analysis) => analysis == null
                ? RlEmptyState(
                    glyph: RlGlyphs.trend,
                    title: strings.analysisEmptyTitle,
                    message: strings.analysisEmptyBody,
                  )
                : _Body(sessionId: sessionId, analysis: analysis),
          ),
    );
  }
}

class _Body extends StatefulWidget {
  const _Body({required this.sessionId, required this.analysis});

  final String sessionId;
  final SessionAnalysis analysis;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  /// One per sector index, so a tap on the map can find its card.
  final Map<int, GlobalKey> _cards = <int, GlobalKey>{};

  void _showCard(SectorVerdict sector) {
    final BuildContext? card = _cards[sector.index]?.currentContext;
    if (card == null) return;
    Scrollable.ensureVisible(
      card,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppDurations.entrance,
      curve: AppCurves.enter,
    );
  }

  @override
  Widget build(BuildContext context) {
    final SessionAnalysis analysis = widget.analysis;
    final int losing = analysis.sectors
        .where((SectorVerdict s) => s.focus != null)
        .length;

    // Not a lazy list: the map scrolls to cards that are still off screen.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.xl,
        AppSpacing.page,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Header(analysis: analysis),
          const SizedBox(height: AppSpacing.lg),
          SectorLossMap(sectors: analysis.sectors, onSectorTap: _showCard),
          const SizedBox(height: AppSpacing.md),
          for (final (int i, SectorVerdict sector) in analysis.sectors.indexed)
            Padding(
              key: _cards.putIfAbsent(sector.index, GlobalKey.new),
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: SectorVerdictCard(
                sector: sector,
                lapNumber: analysis.lapNumber,
                isDerived: analysis.isDerivedSectors,
                // Sorted by loss, so the first is the one to work on.
                isBiggestLoss: i == 0 && losing > 1,
              ),
            ),
          _CompareRow(sessionId: widget.sessionId, analysis: analysis),
        ],
      ),
    );
  }
}

/// The total on the table, and which lap it is read from.
class _Header extends StatelessWidget {
  const _Header({required this.analysis});

  final SessionAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int delta = analysis.deltaMs;
    final int? referenceLap = analysis.referenceLapNumber;
    final String seconds = (delta.abs() / 1000).toStringAsFixed(2);
    final bool isBehind = delta >= SectorVerdict.onPaceMs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          isBehind
              ? strings.analysisTotalBehind(seconds)
              : referenceLap != null
              ? strings.analysisTotalAhead(seconds, referenceLap)
              : strings.analysisTotalOnPace,
          style: AppTypography.numeric(
            size: 28,
            color: isBehind ? palette.ink : palette.success,
          ).copyWith(letterSpacing: -0.6),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          strings.analysisSubjectLap(analysis.lapNumber),
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({required this.sessionId, required this.analysis});

  final String sessionId;
  final SessionAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return RlListRow(
      label: strings.analysisChangeReference,
      value: switch (analysis.referenceLapNumber) {
        null => strings.analysisReferenceBest,
        final int lap => strings.sessionSummaryLapNumber(lap),
      },
      onTap: () => showAnalysisReferenceSheet(
        context: context,
        sessionId: sessionId,
        lapNumbers: analysis.lapNumbers,
      ),
    );
  }
}
