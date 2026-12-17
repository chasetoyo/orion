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
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_empty_state.dart';
import '../../../widgets/rl_glyph.dart';
import '../../../widgets/rl_pressable.dart';
import '../../../widgets/rl_scaffold.dart';
import '../application/lap_analysis.dart';
import '../application/sessions_providers.dart';
import 'lap_playback_screen.dart';
import 'widgets/lap_gap_chart.dart';
import 'widgets/lap_quality_sheet.dart';

/// Every lap of a session, best and slowest called out.
class LapTimesScreen extends ConsumerWidget {
  const LapTimesScreen({required this.sessionId, super.key});

  static Route<void> route(String sessionId) {
    return MaterialPageRoute<void>(
      builder: (_) => LapTimesScreen(sessionId: sessionId),
    );
  }

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AsyncValue<List<StoredLap>> laps = ref.watch(
      sessionLapsProvider(sessionId),
    );
    final LapTime? optimalLap = ref
        .watch(sessionOptimalLapProvider(sessionId))
        .valueOrNull;

    return RlScaffold(
      appBar: RlAppBar(title: strings.lapTimesTitle, showBackButton: true),
      body: laps.when(
        loading: () => const SizedBox.shrink(),
        error: (Object error, StackTrace _) => RlEmptyState(
          glyph: RlGlyphs.warning,
          title: strings.errorTitle,
          message: strings.errorUnknown,
        ),
        data: (List<StoredLap> value) {
          if (value.isEmpty) {
            return RlEmptyState(
              glyph: RlGlyphs.laps,
              title: strings.errorNotFound,
              message: strings.sessionsEmptyBody,
            );
          }
          final BestAndWorstLap bestWorst = LapAnalysis.bestAndWorstLap(value);
          final int count = value.length + (optimalLap != null ? 1 : 0);
          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.sm,
                  AppSpacing.page,
                  AppSpacing.lg,
                ),
                child: LapGapChart(
                  laps: value,
                  best: bestWorst.best,
                  onLapTap: (int lapNumber) => Navigator.of(context).push(
                    LapPlaybackScreen.route(
                      sessionId: sessionId,
                      lapNumber: lapNumber,
                    ),
                  ),
                ),
              ),
              const _TableHead(),
              for (int index = 0; index < count; index++) ...<Widget>[
                if (index > 0)
                  Divider(
                    height: 1,
                    indent: AppSpacing.page,
                    endIndent: AppSpacing.page,
                    color: context.palette.hairline,
                  ),
                if (index == value.length)
                  _OptimalLapRow(optimalLap: optimalLap!)
                else
                  _LapRow(
                    lap: value[index],
                    isBest: value[index].id == bestWorst.best?.id,
                    isWorst: value[index].id == bestWorst.worst?.id,
                    best: bestWorst.best,
                    onTap: value[index].isClosed
                        ? () => Navigator.of(context).push(
                            LapPlaybackScreen.route(
                              sessionId: sessionId,
                              lapNumber: value[index].lapNumber,
                            ),
                          )
                        : null,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TableHead extends StatelessWidget {
  const _TableHead();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final TextStyle? style = context.typography.labelSmall?.copyWith(
      color: context.palette.inkMuted,
    );
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.page,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 38,
                child: Text(strings.lapTimesColumnLap, style: style),
              ),
              Expanded(child: Text(strings.lapTimesColumnTime, style: style)),
              Text(strings.lapTimesColumnDelta, style: style),
            ],
          ),
        ),
        Divider(height: 1, color: context.palette.hairline),
      ],
    );
  }
}

class _LapRow extends StatelessWidget {
  const _LapRow({
    required this.lap,
    required this.isBest,
    required this.isWorst,
    required this.best,
    required this.onTap,
  });

  final StoredLap lap;
  final bool isBest;
  final bool isWorst;
  final StoredLap? best;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String label = lap.isOutLap
        ? strings.sessionSummaryOutLap
        : strings.sessionSummaryLapNumber(lap.lapNumber);

    // The best lap is the reference everything else is measured against, so
    // showing its own delta ("+0.00") next to it would be noise, not
    // information.
    final int? lapMs = lap.durationMs;
    final int? bestMs = best?.durationMs;
    final String? delta = (!isBest && lapMs != null && bestMs != null)
        ? '+${((lapMs - bestMs) / 1000).toStringAsFixed(3)}'
        : null;
    // Red where the gap is 1.5% or more — the same line the chart draws —
    // rather than only for the single slowest lap.
    final bool slow =
        lapMs != null && bestMs != null && (lapMs - bestMs) / bestMs >= 0.015;

    // A lap that isn't clean is dimmed and named. `unclassified` is dimmed
    // too — it has not been judged, and letting it read as clean would launder
    // every session recorded before the classifier existed.
    final bool isClean = lap.quality.isClean;

    // Green, not the mini-sector purple: this row is the time to beat, not a
    // delta against one.
    final Color textTone = isBest
        ? palette.success
        : (isClean ? palette.ink : palette.inkMuted);
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 38,
            child: Text(
              lap.isOutLap ? strings.sessionSummaryOutLap : '${lap.lapNumber}',
              style: context.typography.bodyMedium?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  lap.duration?.label ?? '—',
                  style: AppTypography.numeric(size: 16, color: textTone),
                ),
                if (!isClean)
                  Text(
                    LapQualityCopy.label(lap.quality, strings),
                    style: context.typography.labelSmall?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            delta ?? '—',
            style: AppTypography.numeric(
              size: 16,
              color: slow ? palette.danger : palette.ink,
            ),
          ),
        ],
      ),
    );

    // A non-clean lap's tap explains the verdict; a clean one plays back.
    // Both are the same gesture on purpose — the row always answers.
    final VoidCallback? action = isClean
        ? onTap
        : () => showLapQualitySheet(context, lap);

    if (action == null) return content;
    return RlPressable(
      onPressed: action,
      scale: 0.99,
      semanticLabel: label,
      child: content,
    );
  }
}

class _OptimalLapRow extends StatelessWidget {
  const _OptimalLapRow({required this.optimalLap});

  final LapTime optimalLap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              strings.sessionSummaryOptimalLap,
              style: context.typography.bodyLarge?.copyWith(
                color: palette.accent,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          Text(
            optimalLap.label,
            style: AppTypography.numeric(size: 16, color: palette.accent),
          ),
        ],
      ),
    );
  }
}
