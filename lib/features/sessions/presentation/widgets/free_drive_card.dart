import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_score_bar.dart';
import '../../../../widgets/rl_stat_tile.dart';
import '../../application/score_display.dart';

/// What a session with no laps gets instead of a scorecard.
///
/// `score_reasons` distinguishes `no_laps` from `insufficient_laps` for exactly
/// this branch: a free drive is not a circuit session that went wrong, and
/// rendering it as four score slots with three empty would report a defect
/// where there is none. Distance, duration, top speed, peak G — and Control,
/// the one score a drive with no laps still earns, because grip usage needs an
/// accelerometer rather than a start line.
class FreeDriveCard extends StatelessWidget {
  const FreeDriveCard({
    required this.summary,
    required this.units,
    this.wallClock,
    super.key,
  });

  final StoredSessionSummary summary;
  final UnitSystem units;

  /// End minus start. Deliberately preferred over
  /// [StoredSessionSummary.totalTime], which sums lap durations and is
  /// therefore zero on a drive with no laps — the one figure on this card that
  /// cannot come from the summary.
  final Duration? wallClock;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? control = summary.scoreControl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          strings.freeDriveTitle,
          style: context.typography.titleMedium?.copyWith(color: palette.ink),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          strings.freeDriveBody,
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: AppSpacing.md,
          mainAxisSpacing: AppSpacing.md,
          childAspectRatio: 1.7,
          children: <Widget>[
            RlStatTile(
              icon: Icons.straighten_rounded,
              value: switch (summary.totalDistanceM) {
                final double metres => Distance.fromMetres(
                  metres,
                ).lengthLabel(units, strings),
                null => '—',
              },
              label: strings.freeDriveDistance,
            ),
            RlStatTile(
              icon: Icons.schedule_rounded,
              value: switch (wallClock) {
                final Duration elapsed => LapTime.fromMilliseconds(
                  elapsed.inMilliseconds,
                ).label,
                null => '—',
              },
              label: strings.freeDriveDuration,
            ),
            RlStatTile(
              icon: Icons.speed_outlined,
              value: switch (summary.topSpeedMph) {
                final double mph => Speed.fromMph(mph).label(units, strings),
                null => '—',
              },
              label: strings.sessionSummaryTopSpeed,
            ),
            RlStatTile(
              icon: Icons.rotate_90_degrees_ccw_rounded,
              value: switch (summary.topAccelG) {
                final double g => strings.cornerGForce(g.toStringAsFixed(2)),
                null => '—',
              },
              label: strings.freeDrivePeakG,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        // The one score a free drive earns, shown on its own rather than as
        // the survivor of a grid of four.
        if (control != null)
          RlScoreBar(
            label: ScoreDisplay.label(SessionScore.control, strings),
            value: control,
            fraction: SessionScore.control.fractionOf(control),
          )
        else
          RlScoreBar.unavailable(
            label: ScoreDisplay.label(SessionScore.control, strings),
            reason: ScoreDisplay.explainOrDefault(
              SessionScore.control,
              summary.scoreReasons,
              strings,
            ),
          ),
      ],
    );
  }
}
