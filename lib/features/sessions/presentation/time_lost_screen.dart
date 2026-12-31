import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/units/lap_time.dart';
import '../../../core/units/measurement_labels.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/database/stored_session.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_failure_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_title_bar.dart';
import '../application/lap_analysis.dart';
import '../application/lap_trace_providers.dart';
import '../application/retry_saved_session.dart';
import '../application/sector_spans.dart';
import '../application/session_time_lost.dart';
import 'widgets/graph_title.dart';
import 'widgets/loss_curve.dart';
import 'widgets/pick_bars.dart';
import 'widgets/screen_explanation.dart';

/// Where each lap lost time to the best sectors of the session.
class TimeLostScreen extends ConsumerWidget {
  const TimeLostScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'time_lost'),
    builder: (_) => TimeLostScreen(sessionId: sessionId),
  );

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<SessionTimeLost?> lost = ref.watch(
      sessionTimeLostProvider(sessionId),
    );
    return RlScaffold(
      appBar: RlTitleBar(
        title: strings.timeLostTitle,
        actions: <Widget>[
          if (lost.valueOrNull != null)
            ExplanationButton(ScreenExplanation.timeLost(strings)),
        ],
      ),
      body: lost.when(
        skipLoadingOnReload: true,
        loading: () => const SizedBox.shrink(),
        error: (Object error, StackTrace _) => RlFailureState(
          error: error,
          onRetry: () => retrySavedSession(ref, sessionId),
        ),
        data: (SessionTimeLost? lost) => lost == null
            ? RlEmptyState(
                glyph: RlGlyphs.laps,
                title: strings.timeLostEmptyTitle,
                message: strings.timeLostEmptyBody,
              )
            : _Laps(lost: lost),
      ),
    );
  }
}

class _Laps extends StatefulWidget {
  const _Laps({required this.lost});

  final SessionTimeLost lost;

  @override
  State<_Laps> createState() => _LapsState();
}

class _LapsState extends State<_Laps> {
  /// Null until a lap is tapped, which shows the best one.
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final SessionTimeLost lost = widget.lost;
    final StoredLap best =
        LapAnalysis.bestAndWorstLap(lost.laps).best ?? lost.laps.first;
    final StoredLap lap = lost.laps.firstWhere(
      (StoredLap l) => l.lapNumber == _picked,
      orElse: () => best,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.lg,
        AppSpacing.page,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        ExplanationLine(ScreenExplanation.timeLost(strings)),
        const SizedBox(height: AppSpacing.lg),
        GraphTitle(strings.timeLostPerLap),
        PickBars(
          barWidth: 20,
          height: 84,
          bars: <PickBar>[
            for (final StoredLap l in lost.laps)
              (
                number: l.lapNumber,
                ms: lost.lostMs(l),
                semanticLabel:
                    '${_lostTitle(strings, lost, l)} '
                    '${_seconds(strings, _shownLoss(lost, l))}',
              ),
          ],
          picked: lap.lapNumber,
          onPick: (int number) => setState(() => _picked = number),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Headline(lost: lost, lap: lap, isBest: lap.id == best.id),
        if (lost.curveOf(lap.lapNumber) != null)
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.lg),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: context.palette.surface,
              border: Border.all(color: context.palette.hairline),
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.xl),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                GraphTitle(strings.timeLostAlongLap),
                LossCurve(lost: lost, lapNumber: lap.lapNumber),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        _Sectors(lost: lost, lap: lap),
      ],
    );
  }
}

/// What [lap] lost, between the two times as they are printed.
int _shownLoss(SessionTimeLost lost, StoredLap lap) => lap.duration!.asShown
    .differenceTo(LapTime.fromMilliseconds(lost.optimalMs).asShown);

/// A lap that doesn't count can be quicker than the best sectors: a cut
/// corner, usually.
String _lostTitle(AppStrings strings, SessionTimeLost lost, StoredLap lap) =>
    _shownLoss(lost, lap) < 0
    ? strings.timeLostLapGained(lap.lapNumber)
    : strings.timeLostLap(lap.lapNumber);

String _seconds(AppStrings strings, int ms) =>
    strings.timeLostSeconds((ms.abs() / 1000).toStringAsFixed(2));

class _Headline extends StatelessWidget {
  const _Headline({
    required this.lost,
    required this.lap,
    required this.isBest,
  });

  final SessionTimeLost lost;
  final StoredLap lap;
  final bool isBest;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int loss = _shownLoss(lost, lap);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _lostTitle(strings, lost, lap),
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _seconds(strings, loss),
                  style: AppTypography.numeric(
                    size: 46,
                    color: switch (loss) {
                      > 0 => palette.danger,
                      < 0 => palette.success,
                      _ => palette.ink,
                    },
                    weight: FontWeight.w800,
                  ).copyWith(letterSpacing: -1.9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  lap.duration!.shortLabel,
                  style: AppTypography.numeric(
                    size: 18,
                    color: isBest ? palette.success : palette.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  strings.timeLostOptimal(
                    LapTime.fromMilliseconds(lost.optimalMs).shortLabel,
                  ),
                  style: context.typography.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Each sector's time and gap, the biggest loss in red.
class _Sectors extends StatelessWidget {
  const _Sectors({required this.lost, required this.lap});

  final SessionTimeLost lost;
  final StoredLap lap;

  /// Between the two times as printed. Null when there is no time.
  int? _gap(SectorSpan span) => switch (span.ms) {
    null => null,
    final int ms => LapTime.fromMilliseconds(ms).asShown.differenceTo(
      LapTime.fromMilliseconds(lost.bestMsOf(span)).asShown,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final List<SectorSpan> spans = lost.spansOf(lap);
    final List<int?> gaps = <int?>[for (final SectorSpan s in spans) _gap(s)];
    final int most = gaps.nonNulls.fold(0, (int a, int b) => a > b ? a : b);
    return Column(
      children: <Widget>[
        for (final (int i, SectorSpan span) in spans.indexed) ...<Widget>[
          if (i > 0) Divider(height: 1, color: context.palette.hairline),
          _SectorRow(
            span: span,
            bestMs: lost.bestMsOf(span),
            bestLap: lost.sectors[span.first].lapNumber,
            gapMs: gaps[i],
            isWorst: most > 0 && gaps[i] == most,
            counts: lap.quality.isClean,
          ),
        ],
      ],
    );
  }
}

class _SectorRow extends StatelessWidget {
  const _SectorRow({
    required this.span,
    required this.bestMs,
    required this.bestLap,
    required this.gapMs,
    required this.isWorst,
    required this.counts,
  });

  final SectorSpan span;

  /// The best times through its sectors, added up.
  final int bestMs;

  /// The lap that drove the best. Only means something for a single sector.
  final int bestLap;
  final int? gapMs;
  final bool isWorst;

  /// Whether the lap can hold a best.
  final bool counts;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final int? ms = span.ms;
    final int? gapMs = this.gapMs;
    final bool isBest = counts && span.isTimed && ms == bestMs;
    final String best = LapTime.fromMilliseconds(bestMs).shortLabel;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(switch (span.last - span.first) {
                  0 => strings.analysisSector(span.first + 1),
                  1 => strings.timeLostSectorPair(
                    span.first + 1,
                    span.last + 1,
                  ),
                  _ => strings.timeLostSectorRun(span.first + 1, span.last + 1),
                }, style: context.typography.titleMedium),
                const SizedBox(height: AppSpacing.xxs),
                Text(switch (ms) {
                  null when span.isCombined => strings.timeLostSectorsMissing(
                    best,
                  ),
                  null => strings.timeLostSectorMissing(best, bestLap),
                  final int own when span.isCombined =>
                    strings.timeLostSectorsBest(
                      LapTime.fromMilliseconds(own).shortLabel,
                      best,
                    ),
                  final int own when isBest => strings.timeLostSectorIsBest(
                    LapTime.fromMilliseconds(own).shortLabel,
                  ),
                  final int own => strings.timeLostSectorBest(
                    LapTime.fromMilliseconds(own).shortLabel,
                    best,
                    bestLap,
                  ),
                }, style: context.typography.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            switch (gapMs) {
              null => strings.gpsValueUnknown,
              _ when isBest => strings.timeLostBest,
              final int gap => LapTime.fromMilliseconds(
                gap,
              ).deltaLabel(const LapTime.zero()),
            },
            style: AppTypography.numeric(
              size: 17,
              color: isBest
                  ? palette.best
                  : isWorst
                  ? palette.danger
                  : (gapMs ?? 0) < 0
                  ? palette.success
                  : palette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
