import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/scoring/score_band.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_notice.dart';
import '../../application/session_insights_providers.dart';
import 'control_gg_diagram.dart';
import 'drilldown_parts.dart';

/// The friction circle the score was read from, then the score's two halves
/// as the scorer computed them.
class ControlDrilldown extends ConsumerWidget {
  const ControlDrilldown({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ApiSessionGg? gg = ref
        .watch(sessionGgProvider(sessionId))
        .valueOrNull;
    final double? grip = summary.controlGripScore;
    final double? smooth = summary.controlSmoothScore;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Still loading or failed: the headline above already carries the
        // score, and the full g-g screen has the error path.
        if (gg != null && gg.points.isNotEmpty)
          DrilldownSection(
            title: strings.scoreControlChart,
            // Stretched so the diagram centres in the page, as the design
            // has it, rather than hugging the section's leading edge.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                ControlGgDiagram(
                  points: gg.points,
                  peakG: summary.topAccelG ?? gg.peakG,
                ),
              ],
            ),
          ),
        // Sessions scored before Perseus sent the halves have only the total;
        // nothing here splits it.
        if (grip != null && smooth != null)
          DrilldownSection(
            title: strings.scoreControlBreakdown,
            child: Column(
              children: <Widget>[
                _Part(
                  label: strings.scoreControlUsingCar,
                  value: grip,
                  note: strings.scoreControlUsingCarNote,
                ),
                _Part(
                  label: strings.scoreControlSmoothness,
                  value: smooth,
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
                child: Text(label, style: DrilldownText.rowLabel(context)),
              ),
              Text(
                '${ScoreScale.shown(value)}',
                style: AppTypography.numeric(
                  size: 20,
                  color: palette.ink,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          DrilldownBar(value: value, thickness: 4),
          const SizedBox(height: AppSpacing.sm),
          Text(
            note,
            style: context.typography.labelMedium?.copyWith(
              fontWeight: FontWeight.w400,
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
