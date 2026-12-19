import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/scoring/score_band.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../application/score_display.dart';
import '../drive_replay_screen.dart';
import '../score_drilldown_screen.dart';

/// What a session with no laps gets instead of a scorecard.
///
/// `score_reasons` distinguishes `no_laps` from `insufficient_laps` for exactly
/// this branch: a free drive is not a circuit session that went wrong, and
/// rendering it as four score slots with three empty would report a defect
/// where there is none. Distance leads, because it is what a drive is
/// measured by; then duration, average moving speed and top speed; then the
/// way in to Control, the one score a drive with no laps still earns, and to
/// the replay.
class FreeDriveCard extends StatelessWidget {
  const FreeDriveCard({
    required this.sessionId,
    required this.summary,
    required this.units,
    this.wallClock,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;
  final UnitSystem units;

  /// End minus start, a fallback for a summary computed before the server sent
  /// [StoredSessionSummary.durationMs]. The server's figure is first-to-last
  /// sample, which is what the drive actually covered.
  final Duration? wallClock;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? control = summary.scoreControl;
    final double? metres = summary.totalDistanceM;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          metres == null
              ? '—'
              : Distance.fromMetres(metres).lengthLabel(units, strings),
          style: AppTypography.numeric(size: 40, color: palette.ink),
        ),
        Text(
          strings.freeDriveDistance,
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Figures(
          figures: <(String, String)>[
            (
              switch (summary.durationMs ?? wallClock?.inMilliseconds) {
                final int ms => LapTime.fromMilliseconds(ms).label,
                null => '—',
              },
              strings.freeDriveDuration,
            ),
            (
              switch (summary.avgSpeedMph) {
                final double mph => Speed.fromMph(mph).label(units, strings),
                null => '—',
              },
              strings.freeDriveAverageSpeed,
            ),
            (
              switch (summary.topSpeedMph) {
                final double mph => Speed.fromMph(mph).label(units, strings),
                null => '—',
              },
              strings.sessionSummaryTopSpeed,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        RlListRow(
          label: ScoreDisplay.label(SessionScore.control, strings),
          value: control == null ? '—' : '${ScoreScale.shown(control)}',
          onTap: () => Navigator.of(
            context,
          ).push(ScoreDrilldownScreen.route(sessionId, SessionScore.control)),
        ),
        Divider(height: 1, color: palette.hairline),
        RlListRow(
          label: strings.freeDriveReplay,
          onTap: () =>
              Navigator.of(context).push(DriveReplayScreen.route(sessionId)),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          strings.freeDriveBody,
          style: context.typography.bodySmall?.copyWith(
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

/// Three figures in one filled, hairline-divided strip.
class _Figures extends StatelessWidget {
  const _Figures({required this.figures});

  final List<(String value, String label)> figures;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
      child: ColoredBox(
        color: palette.surface,
        child: IntrinsicHeight(
          child: Row(
            children: <Widget>[
              for (int i = 0; i < figures.length; i++) ...<Widget>[
                if (i > 0) VerticalDivider(width: 1, color: palette.hairline),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        // Shrinks rather than cutting off: a figure with its
                        // end missing is a different figure.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            figures[i].$1,
                            maxLines: 1,
                            style: AppTypography.numeric(
                              size: 17,
                              color: palette.ink,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          figures[i].$2,
                          style: context.typography.labelSmall?.copyWith(
                            color: palette.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
