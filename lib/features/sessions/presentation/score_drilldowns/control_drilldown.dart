import 'package:flutter/foundation.dart';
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
import '../../../../widgets/rl_tick_gauge.dart';
import '../../application/lap_load.dart';
import '../../application/score_facts.dart';
import '../../application/session_insights_providers.dart';
import '../../application/sessions_providers.dart';
import '../widgets/gg_plot.dart';
import '../widgets/score_readout.dart';
import 'drilldown_parts.dart';

/// The grip wheel, the two halves of the score as the scorer computed them,
/// then where on the best lap the car was braking, turning and accelerating.
class ControlDrilldown extends ConsumerWidget {
  const ControlDrilldown({
    required this.sessionId,
    required this.summary,
    required this.facts,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;
  final ScoreFacts facts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ApiSessionGg? gg = ref
        .watch(sessionGgProvider(sessionId))
        .valueOrNull;
    final int? lap = facts.bestLapNumber;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (gg != null && !gg.isEmpty) ...<Widget>[
          GgPlot(gg: gg, peakG: summary.peakG),
          const SizedBox(height: AppSpacing.lg),
        ],
        // Sessions scored before Perseus sent the halves have only the total.
        DrilldownGrid(
          children: <Widget>[
            if (summary.controlGripScore case final double grip)
              _Meter(label: strings.scoreControlGrip, score: grip),
            if (summary.controlSmoothScore case final double smooth)
              _Meter(label: strings.scoreControlSmoothness, score: smooth),
          ],
        ),
        if (gg != null && lap != null)
          _Lap(sessionId: sessionId, lapNumber: lap, gg: gg),
      ],
    );
  }
}

/// One half of the score, over a row of ticks lit up to it.
class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.score});

  final String label;
  final double score;

  @override
  Widget build(BuildContext context) {
    return DrilldownBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(label, style: scoreLabelStyle(context)),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${ScoreScale.shown(score)}',
            style: AppTypography.numeric(
              size: 34,
              color: context.palette.ink,
            ).copyWith(letterSpacing: -1.3),
          ),
          const SizedBox(height: AppSpacing.sm),
          RlTickMeter(value: score / 10),
        ],
      ),
    );
  }
}

/// The best lap, start line to finish, once for each kind of load.
class _Lap extends ConsumerWidget {
  const _Lap({
    required this.sessionId,
    required this.lapNumber,
    required this.gg,
  });

  final String sessionId;
  final int lapNumber;
  final ApiSessionGg gg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final List<StoredSample>? samples = ref
        .watch(
          sessionLapSamplesProvider((
            sessionId: sessionId,
            lapNumber: lapNumber,
          )),
        )
        .valueOrNull;
    if (samples == null) return const SizedBox.shrink();
    final ApiSessionSegments? segments = ref
        .watch(sessionSegmentsProvider(sessionId))
        .valueOrNull;
    final LapLoad? load = lapLoad(
      samples,
      gg: gg,
      segments: <ApiLapSegment>[
        for (final ApiLapSegment s
            in segments?.segments ?? const <ApiLapSegment>[])
          if (s.lapNumber == lapNumber) s,
      ],
    );
    if (load == null) return const SizedBox.shrink();

    return DrilldownSection(
      title: strings.scoreChartLapNumber(lapNumber),
      child: DrilldownBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final (int i, LoadTrace trace)
                in load.traces.indexed) ...<Widget>[
              if (i > 0) const SizedBox(height: AppSpacing.lg),
              _Lane(trace: trace, load: load),
            ],
            if (load.sectorEnds.length > 1) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              _SectorNames(ends: load.sectorEnds),
            ],
          ],
        ),
      ),
    );
  }
}

/// One kind of load round the lap, against its own hardest moment.
class _Lane extends StatelessWidget {
  const _Lane({required this.trace, required this.load});

  final LoadTrace trace;
  final LapLoad load;

  static const double _height = 46;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final TextStyle? style = scoreLabelStyle(
      context,
    )?.copyWith(color: context.palette.ink, fontWeight: FontWeight.w600);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(switch (trace.kind) {
                  LoadKind.braking => strings.scoreLoadBraking,
                  LoadKind.cornering => strings.scoreLoadCornering,
                  LoadKind.accelerating => strings.scoreLoadAccelerating,
                }, style: style),
              ),
              Text(
                strings.scoreShareOfLap((trace.share * 100).round()),
                style: style,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          CustomPaint(
            size: const Size(double.infinity, _height),
            painter: _LanePainter(
              progress: load.progress,
              g: trace.g,
              peakG: trace.peakG,
              sectorEnds: load.sectorEnds,
              color: context.palette.accent,
              track: context.palette.quietFill,
              gap: context.palette.surface,
            ),
          ),
        ],
      ),
    );
  }
}

class _LanePainter extends CustomPainter {
  const _LanePainter({
    required this.progress,
    required this.g,
    required this.peakG,
    required this.sectorEnds,
    required this.color,
    required this.track,
    required this.gap,
  });

  final List<double> progress;
  final List<double> g;
  final double peakG;
  final List<double> sectorEnds;
  final Color color;
  final Color track;
  final Color gap;

  static const double _headroom = 4;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(AppRadii.sm),
        ),
      )
      ..drawRect(Offset.zero & size, Paint()..color = track);
    for (final double end in sectorEnds) {
      if (end >= 1) continue;
      canvas.drawLine(
        Offset(end * size.width, 0),
        Offset(end * size.width, size.height),
        Paint()
          ..color = gap
          ..strokeWidth = 2,
      );
    }
    if (peakG <= 0) return;
    final Path path = Path()..moveTo(0, size.height);
    for (int i = 0; i < g.length; i++) {
      final double x = progress[i] * size.width;
      // Straight up and down at the ends of each spell: a slope would show
      // load where there was none.
      if (i > 0 && g[i] > 0 && g[i - 1] == 0) path.lineTo(x, size.height);
      path.lineTo(x, size.height - g[i] / peakG * (size.height - _headroom));
      if (g[i] > 0 && i + 1 < g.length && g[i + 1] == 0) {
        path.lineTo(x, size.height);
      }
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LanePainter old) =>
      !listEquals(old.g, g) ||
      !listEquals(old.progress, progress) ||
      !listEquals(old.sectorEnds, sectorEnds) ||
      old.color != color ||
      old.track != track ||
      old.gap != gap;
}

/// "S1" under the middle of each sector.
class _SectorNames extends StatelessWidget {
  const _SectorNames({required this.ends});

  final List<double> ends;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        children: <Widget>[
          for (int i = 0; i < ends.length; i++)
            Expanded(
              flex: (1000 * (ends[i] - (i == 0 ? 0 : ends[i - 1])))
                  .round()
                  .clamp(1, 1000),
              child: Text(
                context.strings.scoreSectorShort(i + 1),
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: context.typography.labelSmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
