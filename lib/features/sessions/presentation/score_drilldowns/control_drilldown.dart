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

/// The friction circle the driver filled, then the two halves of the score as
/// the scorer computed them, each with what it measures.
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
    final List<(String, String, double)> halves = <(String, String, double)>[
      if (summary.controlGripScore case final double grip)
        (strings.scoreControlGrip, strings.scoreControlGripBody, grip),
      if (summary.controlSmoothScore case final double smooth)
        (
          strings.scoreControlSmoothness,
          strings.scoreControlSmoothnessBody,
          smooth,
        ),
    ];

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
        if (halves.isNotEmpty) const SizedBox(height: AppSpacing.md),
        for (final (String label, String body, double value) in halves)
          _Half(label: label, body: body, value: value),
      ],
    );
  }
}

/// One half of the score: its name, its bar and its figure on a line, over
/// what it measures.
class _Half extends StatelessWidget {
  const _Half({required this.label, required this.body, required this.value});

  static const double _labelWidth = 104;
  static const double _figureWidth = 32;

  final String label;
  final String body;
  final double value;

  @override
  Widget build(BuildContext context) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              SizedBox(
                width: scaler.scale(_labelWidth),
                child: Text(label, style: context.typography.bodyLarge),
              ),
              Expanded(child: DrilldownBar(value: value, thickness: 4)),
              SizedBox(
                width: scaler.scale(_figureWidth) + AppSpacing.md,
                child: Text(
                  '${ScoreScale.shown(value)}',
                  textAlign: TextAlign.end,
                  style: AppTypography.numeric(
                    size: 20,
                    color: context.palette.ink,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            body,
            style: context.typography.bodySmall?.copyWith(
              color: context.palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
