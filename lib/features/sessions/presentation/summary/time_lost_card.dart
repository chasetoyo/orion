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
import '../../application/lap_trace_providers.dart';
import '../../application/session_time_lost.dart';
import '../../application/sessions_providers.dart';
import '../widgets/loss_curve.dart';
import 'summary_card.dart';
import 'summary_loading.dart';
import 'summary_routes.dart';

/// How much the best lap gave away to the session's best sectors, and where
/// on the lap it went. Nothing at all on a layout with no sectors to compare.
class TimeLostCard extends ConsumerWidget {
  const TimeLostCard({required this.sessionId, required this.best, super.key});

  final String sessionId;
  final LapTime best;

  static const double _curveHeight = 140;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SessionTimeLost?> answer = ref.watch(
      sessionTimeLostProvider(sessionId),
    );
    final SessionTimeLost? lost = answer.valueOrNull;
    final LapTime? server = ref.watch(sessionOptimalLapProvider(sessionId));
    // The screen behind this card adds up the sectors itself, so its figure
    // wins. The server's stands in while they load, or offline without them.
    final LapTime? optimal = lost == null
        ? server
        : LapTime.fromMilliseconds(lost.optimalMs);
    if (optimal == null) return const SizedBox.shrink();

    final AppStrings strings = context.strings;
    final StoredLap? lap = LapAnalysis.bestAndWorstLap(
      ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
          const <StoredLap>[],
    ).best;
    final bool drawn =
        lost != null && lap != null && lost.curveOf(lap.lapNumber) != null;
    // The curve runs along the driving line, so without one there is no place
    // to keep.
    final bool expected =
        answer.isFirstLoad &&
        ref.watch(sessionDrivingLineProvider(sessionId)) != null;
    final int gapMs = best.asShown.differenceTo(optimal.asShown);
    return SummaryCard.next(
      title: strings.summaryTimeLost,
      note: lap == null ? null : strings.summaryVsBestSectors(lap.lapNumber),
      route: () => SummaryRoutes.timeLost(sessionId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            strings.timeLostSeconds((gapMs / 1000).toStringAsFixed(2)),
            style: AppTypography.numeric(
              size: 32,
              color: context.palette.ink,
            ).copyWith(letterSpacing: -1.1),
          ),
          if (drawn || expected) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            LoadingGraph(
              height: _curveHeight,
              child: drawn
                  ? LossCurve(
                      lost: lost,
                      lapNumber: lap.lapNumber,
                      height: _curveHeight,
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}
