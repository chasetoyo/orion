import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/scoring/score_band.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../core/units/measurements.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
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
        const SizedBox(height: AppSpacing.xxs),
        _Distance(metres: metres, units: units),
        const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
        _Figures(
          figures: <(RlGlyphs, String, String)>[
            (
              RlGlyphs.stopwatch,
              switch (summary.durationMs ?? wallClock?.inMilliseconds) {
                final int ms => _clock(Duration(milliseconds: ms)),
                null => '—',
              },
              strings.freeDriveDuration,
            ),
            (
              RlGlyphs.average,
              switch (summary.avgSpeedMph) {
                final double mph => Speed.fromMph(mph).label(units, strings),
                null => '—',
              },
              strings.freeDriveAverageSpeed,
            ),
            (
              RlGlyphs.gauge,
              switch (summary.topSpeedMph) {
                final double mph => Speed.fromMph(mph).label(units, strings),
                null => '—',
              },
              strings.sessionSummaryTopSpeed,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
        RlListRow(
          glyph: RlGlyphs.crosshair,
          label: ScoreDisplay.label(SessionScore.control, strings),
          value: control == null ? '—' : '${ScoreScale.shown(control)}',
          onTap: () => Navigator.of(
            context,
          ).push(ScoreDrilldownScreen.route(sessionId, SessionScore.control)),
        ),
        Divider(height: 1, color: palette.hairline),
        RlListRow(
          glyph: RlGlyphs.playOutline,
          label: strings.freeDriveReplay,
          onTap: () =>
              Navigator.of(context).push(DriveReplayScreen.route(sessionId)),
        ),
        const SizedBox(height: AppSpacing.md + AppSpacing.xxs),
        Text(
          strings.freeDriveBody,
          style: context.typography.bodySmall?.copyWith(
            fontSize: 13,
            height: 1.4,
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }

  /// Whole seconds: a drive is tens of minutes, so milliseconds are noise.
  static String _clock(Duration d) {
    final int h = d.inHours;
    final String m = (d.inMinutes % 60).toString().padLeft(h > 0 ? 2 : 1, '0');
    final String s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}

/// "25.99 mi driven": the figure large, its unit and verb set smaller on the
/// same baseline.
class _Distance extends StatelessWidget {
  const _Distance({required this.metres, required this.units});

  final double? metres;
  final UnitSystem units;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final Distance? distance = metres == null
        ? null
        : Distance.fromMetres(metres!);
    final double? value = switch (units) {
      UnitSystem.imperial => distance?.miles,
      UnitSystem.metric => distance?.kilometres,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          value == null
              ? '—'
              : NumberFormat.decimalPatternDigits(
                  locale: strings.localeName,
                  decimalDigits: 2,
                ).format(value),
          style: AppTypography.numeric(
            size: 40,
            color: palette.ink,
          ).copyWith(letterSpacing: -1.2),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          switch (units) {
            UnitSystem.imperial => strings.unitMilesShort,
            UnitSystem.metric => strings.unitKilometresShort,
          },
          style: context.typography.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            color: palette.ink,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          strings.freeDriveDriven,
          style: context.typography.bodyMedium?.copyWith(
            fontSize: 14,
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

/// Three figures in one filled, hairline-divided strip, each under its mark.
class _Figures extends StatelessWidget {
  const _Figures({required this.figures});

  final List<(RlGlyphs glyph, String value, String label)> figures;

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
                    padding: const EdgeInsets.all(
                      AppSpacing.md + AppSpacing.xxs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        RlGlyph(figures[i].$1, size: 18, color: palette.accent),
                        const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
                        // Shrinks rather than cutting off: a figure with its
                        // end missing is a different figure.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            figures[i].$2,
                            maxLines: 1,
                            style: AppTypography.numeric(
                              size: 17,
                              color: palette.ink,
                              weight: FontWeight.w600,
                            ).copyWith(letterSpacing: 0),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
                        Text(
                          figures[i].$3,
                          style: context.typography.bodySmall?.copyWith(
                            fontSize: 13,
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
