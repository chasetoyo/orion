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
import '../../application/session_insights_providers.dart';
import '../widgets/gg_plot.dart';
import 'drilldown_parts.dart';

/// The friction circle the score was read from, then how smoothly the car was
/// loaded, as the scorer computed it.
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
    final double? smooth = summary.controlSmoothScore;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Still loading or failed: the headline above already carries the
        // score, and the full g-g screen has the error path.
        if (gg != null && !gg.isEmpty)
          DrilldownSection(
            title: strings.scoreControlChart,
            // Stretched so the diagram centres in the page, as the design
            // has it, rather than hugging the section's leading edge.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[GgPlot(gg: gg, peakG: summary.peakG)],
            ),
          ),
        // Sessions scored before Perseus sent the halves have only the total.
        if (smooth != null)
          DrilldownSection(
            title: strings.scoreControlSmoothness,
            child: _Smoothness(value: smooth),
          ),
      ],
    );
  }
}

class _Smoothness extends StatelessWidget {
  const _Smoothness({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: DrilldownBar(value: value, thickness: 4)),
            const SizedBox(width: AppSpacing.md),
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
        Text(
          context.strings.scoreControlSmoothnessNote,
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}
