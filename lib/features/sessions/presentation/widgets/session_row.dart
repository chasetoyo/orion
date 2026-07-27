import 'package:flutter/material.dart';

import '../../../../core/localization/date_formatting.dart';
import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/session_listing.dart';

/// One session in the list: track and layout, when it was, the best lap, and
/// the score as a corner chip.
class SessionRow extends StatelessWidget {
  const SessionRow({required this.listing, required this.onTap, super.key});

  final SessionListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final StoredSession session = listing.session;
    final StoredSessionSummary? summary = session.summary;
    final String trackName = session.trackName ?? strings.sessionsUnknownTrack;

    return RlPressable(
      onPressed: onTap,
      scale: 0.99,
      semanticLabel: trackName,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    trackName,
                    style: context.typography.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _subtitle(session, strings),
                    style: context.typography.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (summary?.bestLap case final LapTime bestLap) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      bestLap.label,
                      style: AppTypography.numeric(
                        size: 17,
                        color: palette.ink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            // A session with no summary yet reads as "scoring" rather than a
            // zero — Perseus computes summaries asynchronously, and a session
            // this sync just learned about may not have one yet.
            if (summary?.scoreOverall case final double score)
              RlScoreChip(score: score)
            else
              Text(
                strings.sessionsScoring,
                style: context.typography.labelMedium?.copyWith(
                  color: palette.inkFaint,
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _subtitle(StoredSession session, AppStrings strings) {
    final List<String> parts = <String>[
      if (session.configName != null) session.configName!,
      if (session.startedAt case final DateTime startedAt)
        DateFormatting.mediumDate(startedAt, strings.localeName),
    ];
    return parts.join(' · ');
  }
}
