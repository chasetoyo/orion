import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../application/lap_analysis.dart';
import '../../application/sessions_providers.dart';
import '../../application/summary_providers.dart';

/// The best lap, large, and what it is measured against: the driver's previous
/// best here, or the news that there wasn't one.
class BestLapRow extends ConsumerWidget {
  const BestLapRow({required this.session, required this.best, super.key});

  final StoredSession session;
  final LapTime best;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final StoredLap? lap = LapAnalysis.bestAndWorstLap(
      ref.watch(sessionLapsProvider(session.id)).valueOrNull ??
          const <StoredLap>[],
    ).best;
    final BestLapStanding standing = ref.watch(
      bestLapStandingProvider(session.id),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  lap == null
                      ? strings.summaryBestLapTitle
                      : strings.summaryBestLapOnLap(lap.lapNumber),
                  style: context.typography.bodyMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: palette.inkMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                // Shrinks rather than cutting off: a figure with its end
                // missing is a different figure.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.bottomStart,
                  child: Text(
                    best.shortLabel,
                    style: AppTypography.numeric(
                      size: 60,
                      color: palette.ink,
                      weight: FontWeight.w800,
                    ).copyWith(height: 1.1, letterSpacing: -2.4),
                  ),
                ),
              ],
            ),
          ),
          if (standing.kind != BestLapStandingKind.unknown) ...<Widget>[
            const SizedBox(width: AppSpacing.md),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.42),
              child: Padding(
                padding: const EdgeInsets.only(
                  bottom: AppSpacing.xs + AppSpacing.xxs,
                ),
                child: _Standing(best: best, standing: standing),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Standing extends StatelessWidget {
  const _Standing({required this.best, required this.standing});

  final LapTime best;
  final BestLapStanding standing;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final TextStyle? news = context.typography.titleSmall?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: palette.ink,
    );
    final LapTime? previous = standing.previousBest;

    final Widget? lead = switch (standing.kind) {
      BestLapStandingKind.againstPrevious when previous != null => Text(
        best.asShown.deltaLabel(previous.asShown),
        style: AppTypography.numeric(
          size: 20,
          color: best.asShown.differenceTo(previous.asShown) > 0
              ? palette.danger
              : palette.success,
        ).copyWith(height: 1.1),
      ),
      BestLapStandingKind.firstTimeHere => Text(
        strings.summaryFirstTimeHere,
        textAlign: TextAlign.end,
        style: news,
      ),
      BestLapStandingKind.firstTimeInCar => Text(
        strings.summaryFirstTimeInCar,
        textAlign: TextAlign.end,
        style: news,
      ),
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (lead != null) ...<Widget>[
          lead,
          const SizedBox(height: AppSpacing.xxs),
        ],
        Text(
          standing.kind == BestLapStandingKind.againstPrevious
              ? strings.summaryVsPreviousBest
              : strings.summaryTimeToBeat,
          textAlign: TextAlign.end,
          style: context.typography.bodySmall?.copyWith(
            fontSize: 13,
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}
