import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/scoring/score_band.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/driver_history.dart';
import '../../../services/api/models/session_analysis.dart';
import '../../../services/api/models/session_scoring.dart';
import '../../../services/api/shared_session_id.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_page_width.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_tick_gauge.dart';
import '../../../widgets/rl_title_bar.dart';
import '../../history/application/history_providers.dart';
import '../application/pace_days.dart';
import '../application/score_display.dart';
import '../application/score_facts.dart';
import '../application/score_notes.dart';
import '../application/sector_times.dart';
import '../application/session_insights_providers.dart';
import '../application/sessions_providers.dart';
import 'score_drilldown_screen.dart';
import 'score_drilldowns/drilldown_parts.dart';
import 'score_drilldowns/improvement_drilldown.dart' show perLapChange;
import 'score_drilldowns/lap_columns.dart';
import 'widgets/grip_petals.dart';
import 'widgets/lap_graph.dart';
import 'widgets/score_readout.dart';
import 'widgets/screen_explanation.dart';

/// The driver score, and the five scores it is made of. Each opens its own
/// page.
class DriverScoreScreen extends ConsumerWidget {
  const DriverScoreScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'driver_score'),
    builder: (_) => DriverScoreScreen(sessionId: sessionId),
  );

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<StoredSession?> session = ref.watch(
      sessionByIdProvider(sessionId),
    );
    final StoredSession? value = session.valueOrNull;

    return RlScaffold(
      appBar: RlTitleBar(
        title: strings.driverScoreTitle,
        actions: <Widget>[
          if (value?.summary != null)
            ExplanationButton(
              ScreenExplanation.score(SessionScore.overall, strings),
            ),
        ],
      ),
      body: switch (value?.summary) {
        _ when session.isLoading => const SizedBox.shrink(),
        null => RlEmptyState(
          icon: Icons.hourglass_top_rounded,
          title: strings.sessionSummaryScoringTitle,
          message: strings.sessionSummaryScoringBody,
        ),
        final StoredSessionSummary summary => RlPageWidth(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
            ),
            children: <Widget>[
              _Overall(summary: summary),
              const SizedBox(height: AppSpacing.lg),
              _Tiles(session: value!, summary: summary),
            ],
          ),
        ),
      },
    );
  }
}

class _Overall extends StatelessWidget {
  const _Overall({required this.summary});

  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;
    final double? score = summary.scoreOverall;
    final bool unsure = summary.isLowConfidence;
    final String? note = score == null
        ? ScoreDisplay.explainOrDefault(
            SessionScore.overall,
            summary.scoreReasons,
            strings,
          )
        : unsure
        ? strings.scoreLowConfidence
        : null;

    return Column(
      children: <Widget>[
        MergeSemantics(
          child: RlTickGauge(
            value: (score ?? 0) / 10,
            color: score == null
                ? palette.hairline
                : unsure
                ? palette.inkMuted
                : null,
            startLabel: '0',
            endLabel: '100',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  score == null ? '—' : '${ScoreScale.shown(score)}',
                  style: AppTypography.numeric(
                    size: 88,
                    color: score == null || unsure
                        ? palette.inkMuted
                        : palette.ink,
                  ).copyWith(letterSpacing: -4, height: 1),
                ),
                if (score != null)
                  Text(
                    ScoreScale.bandOf(score).label(strings),
                    style: context.typography.titleMedium?.copyWith(
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        ExplanationLine(
          ScreenExplanation.score(SessionScore.overall, strings),
          textAlign: TextAlign.center,
        ),
        if (note != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            note,
            textAlign: TextAlign.center,
            style: context.typography.bodyMedium,
          ),
        ],
      ],
    );
  }
}

/// The five scores by how much each counts towards the overall one, with
/// Improvement last because it doesn't.
class _Tiles extends ConsumerWidget {
  const _Tiles({required this.session, required this.summary});

  final StoredSession session;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ScoreFacts facts = ScoreFacts.of(
      ref.watch(sessionLapsProvider(session.id)).valueOrNull ??
          const <StoredLap>[],
    );
    final LapColumns columns = LapColumns(facts);
    String seconds(int ms) =>
        strings.scoreSignedSeconds(ScoreNotes.signedSeconds(ms));

    return DrilldownGrid(
      children: <Widget>[
        _Tile(
          sessionId: session.id,
          summary: summary,
          score: SessionScore.pace,
          figure: switch ((summary.bestLapMs, summary.paceReferenceMs)) {
            (final int best, final int previous) => seconds(
              ScoreNotes.gapMs(best, previous),
            ),
            _ => null,
          },
          child: _PaceGraph(
            configId: SharedSessionId.matches(session.id)
                ? null
                : session.trackConfigId,
          ),
        ),
        _Tile(
          sessionId: session.id,
          summary: summary,
          score: SessionScore.consistency,
          figure: switch (facts.spreadMs) {
            final double ms => strings.scoreSignedSeconds(
              ScoreNotes.spread(ms),
            ),
            null => null,
          },
          child: LapGraph(
            timesMs: columns.timesMs,
            bandMs: columns.band,
            semanticLabel: strings.scoreLapTimes,
          ),
        ),
        _Tile(
          sessionId: session.id,
          summary: summary,
          score: SessionScore.control,
          figure: switch (summary.peakG) {
            final double g => strings.scoreGPeak(g.toStringAsFixed(2)),
            null => null,
          },
          child: _Grip(sessionId: session.id, peakG: summary.peakG),
        ),
        // No sectors, no Execution on any session here: a tile would ask the
        // driver to fix something they can't.
        if (summary.scoreExecution != null ||
            summary.scoreReasons.reasonFor(SessionScore.execution) !=
                ScoreReason.noSegments)
          _Tile(
            sessionId: session.id,
            summary: summary,
            score: SessionScore.execution,
            figure: switch ((summary.bestLapMs, summary.theoreticalBestMs)) {
              (final int best, final int optimal) => seconds(
                math.max(0, ScoreNotes.gapMs(best, optimal)),
              ),
              _ => null,
            },
            child: _SectorLosses(sessionId: session.id, facts: facts),
          ),
        _Tile(
          sessionId: session.id,
          summary: summary,
          score: SessionScore.improvement,
          figure: perLapChange(strings, facts, summary.scoreImprovement),
          child: LapGraph(
            timesMs: columns.timesMs,
            trend: columns.trend(summary.scoreImprovement),
            semanticLabel: strings.scoreLapTimes,
          ),
        ),
      ],
    );
  }
}

/// One score: its figure, the measurement behind it, and that measurement
/// drawn. A missing score says why instead.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.sessionId,
    required this.summary,
    required this.score,
    required this.figure,
    required this.child,
  });

  final String sessionId;
  final StoredSessionSummary summary;
  final SessionScore score;

  /// The measurement behind the score. Null when there isn't one.
  final String? figure;
  final Widget child;

  static const double _minHeight = 164;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;
    final double? value = summary.score(score);

    return RlPressable(
      onPressed: () => Navigator.of(
        context,
      ).push(ScoreDrilldownScreen.route(sessionId, score)),
      scale: 0.99,
      highlightRadius: AppRadii.sheet,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: DrilldownBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      ScoreDisplay.label(score, strings),
                      style: scoreLabelStyle(context),
                    ),
                  ),
                  RlGlyph(
                    RlGlyphs.chevronRight,
                    size: 16,
                    color: palette.inkMuted,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    value == null ? '—' : '${ScoreScale.shown(value)}',
                    style: AppTypography.numeric(
                      size: 34,
                      color: value == null ? palette.inkMuted : palette.ink,
                    ).copyWith(letterSpacing: -1.3),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: value == null || figure == null
                        ? const SizedBox.shrink()
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: Text(
                              figure!,
                              style: AppTypography.numeric(
                                size: 14,
                                color: palette.ink,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              if (value == null)
                Text(
                  ScoreDisplay.explainOrDefault(
                    score,
                    summary.scoreReasons,
                    strings,
                  ),
                  style: context.typography.bodySmall,
                )
              else
                child,
            ],
          ),
        ),
      ),
    );
  }
}

/// The best lap of each day at this layout, or of each session on a first day.
class _PaceGraph extends ConsumerWidget {
  const _PaceGraph({required this.configId});

  final String? configId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? id = configId;
    final ApiProgress? progress = id == null
        ? null
        : ref
              .watch(progressProvider((trackConfigId: id, vehicleId: null)))
              .valueOrNull;
    return LapGraph(
      timesMs: <int?>[
        if (progress != null)
          for (final PacePoint p in pacePoints(paceDays(progress))) p.bestMs,
      ],
      semanticLabel: context.strings.scorePaceChart,
    );
  }
}

class _Grip extends ConsumerWidget {
  const _Grip({required this.sessionId, required this.peakG});

  final String sessionId;
  final double? peakG;

  static const double _size = 76;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ApiSessionGg? gg = ref
        .watch(sessionGgProvider(sessionId))
        .valueOrNull;
    return SizedBox(
      height: _size,
      child: gg == null || gg.isEmpty
          ? null
          : Center(
              child: GripPetals(gg: gg, peakG: peakG),
            ),
    );
  }
}

/// What the best lap lost in each sector, as bars.
class _SectorLosses extends ConsumerWidget {
  const _SectorLosses({required this.sessionId, required this.facts});

  final String sessionId;
  final ScoreFacts facts;

  static const double _barHeight = 54;

  /// Past this the names would touch.
  static const int _mostNamed = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ApiSessionSegments? segments = ref
        .watch(sessionSegmentsProvider(sessionId))
        .valueOrNull;
    final List<({int number, int lostMs})> sectors =
        <({int number, int lostMs})>[
          if (segments != null)
            for (final SectorTimes s in sectorTimes(
              segments,
              cleanLaps: facts.racingLapNumbers,
            ))
              if (s.lostMs(facts.bestLapNumber) case final int ms)
                (number: s.number, lostMs: ms),
        ];
    if (sectors.isEmpty) return const SizedBox(height: _barHeight);
    final int most = sectors
        .map((({int number, int lostMs}) s) => s.lostMs)
        .reduce(math.max);

    return Semantics(
      image: true,
      label: strings.scoreSectorLosses,
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            for (final ({int number, int lostMs}) s in sectors)
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _LossBar(
                      height: math.max(
                        3,
                        _barHeight * s.lostMs / math.max(1, most),
                      ),
                      color: s.lostMs == 0
                          ? context.palette.best
                          : context.palette.danger,
                    ),
                    if (sectors.length <= _mostNamed) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        strings.scoreSectorShort(s.number),
                        maxLines: 1,
                        style: context.typography.labelSmall?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LossBar extends StatelessWidget {
  const _LossBar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      constraints: const BoxConstraints(maxWidth: 26),
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.all(
          Radius.circular(math.min(AppRadii.sm, height / 2)),
        ),
      ),
    );
  }
}
