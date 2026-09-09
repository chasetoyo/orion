import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_score_bar.dart';
import '../../../../widgets/rl_stat_tile.dart';
import '../../application/score_drilldown.dart';
import '../../application/session_insights_providers.dart';
import '../session_trace_screen.dart';
import '../widgets/gg_plot.dart';
import '../widgets/score_drilldown_view.dart';
import 'drilldown_common.dart';

/// How much of the car's grip was used, and how smoothly it was asked for.
///
/// The score already *is* a picture, so this screen mostly gets out of its way:
/// the g-g endpoint returns the exact envelope the score was computed from, and
/// the empty wedges in it are the coaching moment. The scorer records a
/// never-loaded direction as zero rather than skipping it, precisely so "the
/// driver never braked while turning right" can be said out loud.
///
/// **`aligned: false` suppresses the diagram entirely.** The axes are then the
/// phone's own, the plot is a blob turned by however it was mounted, and a
/// driver reading a mounting angle as a driving flaw is the worst thing this
/// screen could do to them. The two score halves survive: they are
/// rotation-invariant magnitudes, not directions.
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

    if (DrilldownEmptyState.covers(ScoreDrilldown.control, summary)) {
      return DrilldownEmptyState(
        drilldown: ScoreDrilldown.control,
        summary: summary,
      );
    }

    final double score = summary.scoreControl!;
    final ApiSessionGg? gg = ref
        .watch(sessionGgProvider(sessionId))
        .valueOrNull;

    // Prefer the endpoint's own figures over the summary's mirror of them:
    // when both are here they agree, and only the endpoint has them on a
    // session analysed before the summary carried the mirror.
    final double? peakG = gg?.peakG ?? summary.controlPeakG;
    final double? roundness = gg?.roundness ?? summary.controlRoundness;
    final bool aligned = gg?.aligned ?? false;

    return ScoreDrilldownView(
      drilldown: ScoreDrilldown.control,
      headline: DrilldownFormat.score(score),
      subtitle: switch ((peakG, roundness)) {
        (final double peak, final double fill) => strings.controlSummary(
          peak.toStringAsFixed(2),
          (fill.clamp(0.0, 1.0) * 100).round(),
        ),
        _ => null,
      },
      blocks: <Widget>[
        if (gg != null && !gg.isEmpty)
          if (aligned) _Envelope(gg: gg) else const _MountBanner(),
        _Halves(summary: summary),
        if (aligned)
          DrilldownBlock(
            header: strings.controlWhereOnTrack,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.controlWhereOnTrackBody,
                  style: context.typography.bodyMedium?.copyWith(
                    color: context.palette.inkMuted,
                  ),
                ),
                DrilldownLink(
                  label: strings.traceChannelLatG,
                  onTap: () => Navigator.of(context).push(
                    SessionTraceScreen.route(
                      sessionId,
                      channel: TraceChannel.latG,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The friction circle, and the two figures the score reads off it.
class _Envelope extends StatelessWidget {
  const _Envelope({required this.gg});

  final ApiSessionGg gg;

  /// How small a wedge has to be, against the envelope's own largest, before
  /// the plot draws it as never loaded.
  ///
  /// Relative rather than an absolute G figure, because the whole plot is
  /// drawn against `peak_g` for exactly the same reason: a road car on street
  /// tyres and a slick-shod track car have different envelopes and the same
  /// question — did the driver reach everything this car has.
  static const double _emptyFraction = 0.25;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return DrilldownBlock(
      header: strings.controlEnvelopeSection,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GgPlot(
            gg: gg,
            emptyFraction: _emptyFraction,
            brakingLabel: strings.ggAxisBraking,
            powerLabel: strings.ggAxisAccel,
            leftLabel: strings.ggAxisLeft,
            rightLabel: strings.ggAxisRight,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: RlStatTile(
                  icon: Icons.speed_outlined,
                  value: strings.cornerGForce(gg.peakG.toStringAsFixed(2)),
                  label: strings.ggPeakG,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: RlStatTile(
                  icon: Icons.circle_outlined,
                  value: '${(gg.roundness.clamp(0.0, 1.0) * 100).round()}%',
                  label: strings.ggRoundness,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The banner that stands in for the diagram when the axes are the phone's.
class _MountBanner extends StatelessWidget {
  const _MountBanner();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RlNotice(
          message: '${strings.ggUnalignedTitle}. ${strings.ggUnalignedBody}',
          tone: RlNoticeTone.info,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          strings.controlDiagramSuppressed,
          style: context.typography.bodySmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
      ],
    );
  }
}

/// Grip and smoothness, as two bars rather than the one number that blends
/// them.
///
/// They fail for opposite reasons and want contrary advice, which the 60/40
/// blend erases: a 5.8 is a driver who fills the friction circle but stabs at
/// it, *or* one who is silky and never leans on the car.
class _Halves extends StatelessWidget {
  const _Halves({required this.summary});

  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final double? grip = summary.controlGripScore;
    final double? smooth = summary.controlSmoothScore;

    if (grip == null && smooth == null) {
      return DrilldownComponentMissing(message: strings.controlHalvesMissing);
    }

    return DrilldownBlock(
      header: strings.controlHalvesSection,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Half(
            label: strings.controlGripLabel,
            caption: strings.controlGripCaption,
            value: grip,
            strings: strings,
          ),
          _Half(
            label: strings.controlSmoothLabel,
            caption: strings.controlSmoothCaption,
            value: smooth,
            strings: strings,
          ),
        ],
      ),
    );
  }
}

class _Half extends StatelessWidget {
  const _Half({
    required this.label,
    required this.caption,
    required this.value,
    required this.strings,
  });

  final String label;
  final String caption;
  final double? value;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return switch (value) {
      // Pre-weight and genuinely 0–10, unlike the blended Control score, whose
      // p95-per-sector formula never lets it near either end — so these plot
      // against the full range rather than through `SessionScore.fractionOf`.
      final double value => RlScoreBar(
        label: label,
        value: value,
        fraction: (value / 10).clamp(0.0, 1.0),
        caption: caption,
      ),
      null => RlScoreBar.unavailable(
        label: label,
        reason: strings.scoreUnavailable,
        caption: caption,
      ),
    };
  }
}
