import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../widgets/rl_pressable.dart';

/// One segment, with the time available in it and the laps that back the
/// claim.
class OpportunityRow extends StatelessWidget {
  const OpportunityRow({required this.opportunity, this.onTap, super.key});

  final ApiSegmentOpportunity opportunity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final String seconds = (opportunity.lossMs / 1000).toStringAsFixed(2);

    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  // Segment indices are zero-based on the wire; a driver
                  // counts from one.
                  strings.opportunitiesSegment(opportunity.segmentIndex + 1),
                  style: context.typography.bodyLarge?.copyWith(
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  opportunity.bestLapNumber == null
                      ? strings.opportunitiesBacking(opportunity.lapCount)
                      : '${strings.opportunitiesBestOnLap(opportunity.bestLapNumber!)} · '
                            '${strings.opportunitiesBacking(opportunity.lapCount)}',
                  style: context.typography.bodySmall?.copyWith(
                    color: palette.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          Text(
            strings.opportunitiesAvailable(seconds),
            style: AppTypography.numeric(size: 16, color: palette.danger),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      semanticLabel: strings.opportunitiesSegment(opportunity.segmentIndex + 1),
      child: content,
    );
  }
}
