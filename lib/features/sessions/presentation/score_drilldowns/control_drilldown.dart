import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../widgets/rl_notice.dart';
import '../../application/score_notes.dart';
import '../../application/session_insights_providers.dart';
import '../widgets/gg_plot.dart';
import 'drilldown_parts.dart';

/// The friction circle the score was read from, and the score split into the
/// two things it rewards.
class ControlDrilldown extends ConsumerWidget {
  const ControlDrilldown({
    required this.sessionId,
    required this.control,
    super.key,
  });

  final String sessionId;
  final double control;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ApiSessionGg? gg = ref
        .watch(sessionGgProvider(sessionId))
        .valueOrNull;
    // Still loading or failed: the headline above already says the score,
    // and the full g-g screen has the error path.
    if (gg == null || gg.isEmpty) return const SizedBox.shrink();

    final ControlBreakdown? parts = ControlBreakdown.of(
      control: control,
      roundness: gg.roundness,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DrilldownSection(
          title: strings.scoreControlChart,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Said before the picture, as on the g-g screen: a mounting
              // angle read as a driving flaw is worse than no picture.
              if (!gg.aligned) ...<Widget>[
                RlNotice(
                  message:
                      '${strings.ggUnalignedTitle}. ${strings.ggUnalignedBody}',
                  tone: RlNoticeTone.info,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              GgPlot(
                gg: gg,
                brakingLabel: strings.ggAxisBraking,
                powerLabel: strings.ggAxisAccel,
                leftLabel: strings.ggAxisLeft,
                rightLabel: strings.ggAxisRight,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                strings.scoreLegendPeak(gg.peakG.toStringAsFixed(2)),
                style: context.typography.bodySmall?.copyWith(
                  color: context.palette.inkMuted,
                ),
              ),
            ],
          ),
        ),
        if (parts != null)
          DrilldownSection(
            title: strings.scoreControlBreakdown,
            child: Column(
              children: <Widget>[
                _Part(
                  label: strings.scoreControlUsingCar,
                  value: parts.usingTheCar,
                  note: strings.scoreControlUsingCarNote,
                ),
                _Part(
                  label: strings.scoreControlSmoothness,
                  value: parts.smoothness,
                  note: strings.scoreControlSmoothnessNote,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Part extends StatelessWidget {
  const _Part({required this.label, required this.value, required this.note});

  final String label;
  final double value;
  final String note;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(label, style: context.typography.titleMedium),
              ),
              Text(
                value.toStringAsFixed(1),
                style: AppTypography.numeric(size: 20, color: palette.ink),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          DrilldownBar(value: value, thickness: 4),
          const SizedBox(height: AppSpacing.sm),
          Text(
            note,
            style: context.typography.bodySmall?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
