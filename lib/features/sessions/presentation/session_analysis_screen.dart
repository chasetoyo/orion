import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../widgets/rl_activity_dots.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_scroll_cue.dart';
import '../application/sector_analysis.dart';
import '../application/session_analysis_providers.dart';
import '../application/sessions_providers.dart';
import 'widgets/compare_pill.dart';
import 'widgets/lap_picker_sheet.dart';
import 'widgets/playback_controls.dart';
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
            // Measuring against another lap keeps the page up meanwhile.
            skipLoadingOnReload: true,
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

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.sessionId, required this.analysis});

  final String sessionId;
  final SessionAnalysis analysis;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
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

  Future<void> _pickReference() async {
    final ({LapKey? ghost})? choice = await showLapPickerSheet(
      context: context,
      replayed: (
        sessionId: widget.sessionId,
        lapNumber: widget.analysis.lapNumber,
      ),
      current: ref.read(analysisReferenceProvider(widget.sessionId)),
      clearLabel: context.strings.analysisUseBest,
    );
    if (choice == null || !mounted) return;
    await ref
        .read(analysisReferenceProvider(widget.sessionId).notifier)
        .choose(choice.ghost);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SessionAnalysis analysis = widget.analysis;
    final int losing = analysis.sectors
        .where((SectorVerdict s) => s.focus != null)
        .length;
    final LapKey? chosen = ref.watch(
      analysisReferenceProvider(widget.sessionId),
    );
    ComparedLap? named(LapKey? lap) => lap == null
        ? null
        : watchComparedLap(ref, strings, here: widget.sessionId, other: lap);
    final ComparedLap? pill = named(analysis.referenceMissing ? null : chosen);
    final String? reference = switch (named(analysis.reference)) {
      null => null,
      (:final String lap, date: null) => lap,
      (:final String lap, :final String date?) => strings.compareLapOn(
        lap,
        date,
      ),
    };

    return PlaybackViewport(
      builder: (BuildContext context, double height) => Padding(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: _Header(
                    analysis: analysis,
                    // The pill already names the new lap; the old total would
                    // read as its figure.
                    isLoading: ref
                        .watch(sessionAnalysisProvider(widget.sessionId))
                        .isLoading,
                    // Its date is on the pill beside this.
                    reference: named(analysis.reference)?.lap,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                ComparePill(
                  against: pill?.lap ?? strings.analysisReferenceBest,
                  date: pill?.date,
                  onTap: _pickReference,
                ),
              ],
            ),
            if (analysis.referenceMissing) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              RlNotice(message: strings.compareUnavailable),
            ],
            const SizedBox(height: AppSpacing.md),
            // The map stays put, so a pan on it is only ever a pan. The cards
            // scroll beneath it, as the graphs do under a lap's replay.
            Expanded(
              child: SectorLossMap(
                sectors: analysis.sectors,
                samples: analysis.samples,
                onSectorTap: _showCard,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: RlScrollCue(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final (int i, SectorVerdict sector)
                        in analysis.sectors.indexed)
                      Padding(
                        key: _cards.putIfAbsent(sector.index, GlobalKey.new),
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: SectorVerdictCard(
                          sector: sector,
                          lapNumber: analysis.lapNumber,
                          referenceName:
                              reference ??
                              strings.sessionSummaryLapNumber(
                                sector.referenceLapNumber,
                              ),
                          isDerived: analysis.isDerivedSectors,
                          // Sorted by loss, so the first is the one to work on.
                          isBiggestLoss: i == 0 && losing > 1,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The total on the table, and which lap it is read from.
class _Header extends StatelessWidget {
  const _Header({
    required this.analysis,
    required this.reference,
    required this.isLoading,
  });

  final bool isLoading;

  final SessionAnalysis analysis;

  /// The lap measured against, or null for the best sectors.
  final String? reference;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int delta = analysis.deltaMs;
    final String? reference = this.reference;
    final String seconds = (delta.abs() / 1000).toStringAsFixed(2);
    final bool isBehind = delta >= SectorVerdict.onPaceMs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (isLoading)
          const RlActivityDots()
        else
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              isBehind
                  ? strings.analysisTotalBehind(seconds)
                  : reference == null
                  ? strings.analysisTotalOnPace
                  : delta > -SectorVerdict.onPaceMs
                  ? strings.analysisTotalLevel(reference)
                  : strings.analysisTotalAhead(seconds, reference),
              style: AppTypography.numeric(
                size: 22,
                color: isBehind ? palette.ink : palette.success,
              ).copyWith(letterSpacing: -0.6),
            ),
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
