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

/// The two halves of the score as the scorer computed them, then the friction
/// circle the grip half was read from.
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
    final List<(String, double)> halves = <(String, double)>[
      if (summary.controlGripScore case final double grip)
        (strings.scoreControlGrip, grip),
      if (summary.controlSmoothScore case final double smooth)
        (strings.scoreControlSmoothness, smooth),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Sessions scored before Perseus sent the halves have only the total.
        if (halves.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          for (final (String label, double value) in halves)
            _Half(label: label, value: value),
        ],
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
      ],
    );
  }
}

/// One half of the score: its name, its bar and its figure on a line.
class _Half extends StatelessWidget {
  const _Half({required this.label, required this.value});

  static const double _labelWidth = 104;
  static const double _figureWidth = 32;

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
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
    );
  }
}
