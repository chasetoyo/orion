import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/score_display.dart';
import '../../application/score_facts.dart';
import '../../application/sessions_providers.dart';

/// The overall score in a ring with its one-line verdict, then the four scores
/// that make it up — each a figure, a bar and one sentence of why.
class ScoreDetail extends ConsumerWidget {
  const ScoreDetail({
    required this.sessionId,
    required this.summary,
    super.key,
  });

  final String sessionId;
  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ScoreFacts facts = ScoreFacts.of(
      ref.watch(sessionLapsProvider(sessionId)).valueOrNull ??
          const <StoredLap>[],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Overall(summary: summary),
        const SizedBox(height: AppSpacing.md),
        for (final SessionScore score in SessionScore.subScores)
          _ScoreRow(
            label: ScoreDisplay.label(score, strings),
            value: summary.score(score),
            note: _note(strings, score, facts),
            unavailable: ScoreDisplay.explainOrDefault(
              score,
              summary.scoreReasons,
              strings,
            ),
          ),
      ],
    );
  }

  String? _note(AppStrings strings, SessionScore score, ScoreFacts facts) {
    switch (score) {
      case SessionScore.pace:
        final double? off = ScoreFacts.offReference(
          summary.bestLapMs,
          summary.paceReferenceMs,
        );
        if (off == null) return null;
        final String percent = _percent(off.abs());
        return off >= 0
            ? strings.scoreNotePaceOff(percent)
            : strings.scoreNotePaceUnder(percent);
      case SessionScore.consistency:
        final double? spread = facts.spreadMs;
        final double? mean = facts.meanMs;
        if (spread == null || mean == null) return null;
        return strings.scoreNoteConsistency(
          (spread / 1000).toStringAsFixed(2),
          LapTime.fromMilliseconds(mean.round()).shortLabel,
        );
      case SessionScore.control:
        final double? g = summary.topAccelG;
        return g == null
            ? null
            : strings.scoreNoteControl(g.toStringAsFixed(2));
      case SessionScore.improvement:
        final double? slope = facts.slopeMsPerLap;
        final double? end = facts.endChangeFraction;
        if (slope == null || end == null) return null;
        final String perLap = (slope.abs() / 1000).toStringAsFixed(2);
        final String percent = _percent(end.abs());
        return slope > 0
            ? strings.scoreNoteImprovementSlower(perLap, percent)
            : strings.scoreNoteImprovementFaster(perLap, percent);
      case SessionScore.overall:
        return null;
    }
  }

  static String _percent(double fraction) =>
      '${(fraction * 100).toStringAsFixed(1)}%';
}

class _Overall extends StatelessWidget {
  const _Overall({required this.summary});

  final StoredSessionSummary summary;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? overall = summary.scoreOverall;
    final ({SessionScore strongest, SessionScore weakest})? contrast =
        scoreContrast(summary);

    String trait(SessionScore score) => switch (score) {
      SessionScore.pace => strings.scoreTraitPace,
      SessionScore.consistency => strings.scoreTraitConsistency,
      SessionScore.control => strings.scoreTraitControl,
      SessionScore.improvement => strings.scoreTraitImprovement,
      SessionScore.overall => '',
    };

    final String headline = contrast == null
        ? strings.scoreHeadlineEven
        : strings.scoreHeadline(
            _capitalise(trait(contrast.strongest)),
            trait(contrast.weakest),
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl + 2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: <Widget>[
            _Ring(value: overall),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: overall == null
                  ? Text(
                      ScoreDisplay.explainOrDefault(
                        SessionScore.overall,
                        summary.scoreReasons,
                        strings,
                      ),
                      style: context.typography.bodyMedium?.copyWith(
                        color: palette.inkMuted,
                      ),
                    )
                  : Text(headline, style: context.typography.titleMedium),
            ),
          ],
        ),
      ),
    );
  }

  static String _capitalise(String text) =>
      text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
}

class _Ring extends StatelessWidget {
  const _Ring({required this.value});

  final double? value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    return SizedBox.square(
      dimension: 68,
      child: CustomPaint(
        painter: _RingPainter(
          fraction: v == null ? 0 : (v / 10).clamp(0.0, 1.0),
          color: v == null ? palette.hairline : RlScoreChip.tone(palette, v),
          track: palette.hairline,
        ),
        child: Center(
          child: Text(
            v == null ? '—' : v.toStringAsFixed(1),
            style: AppTypography.numeric(size: 22, color: palette.ink),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fraction,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Color color;
  final Color track;

  static const double _stroke = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = (Offset.zero & size).deflate(_stroke / 2);
    final Paint base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    if (fraction <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      base
        ..color = color
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.label,
    required this.value,
    required this.note,
    required this.unavailable,
  });

  final String label;
  final double? value;
  final String? note;
  final String unavailable;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    final Color tone = v == null
        ? palette.hairline
        : RlScoreChip.tone(palette, v);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.hairline)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(label, style: context.typography.titleMedium),
                    ),
                    Text(
                      v == null ? '—' : v.toStringAsFixed(1),
                      style: AppTypography.numeric(
                        size: 17,
                        color: palette.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                  child: SizedBox(
                    height: 4,
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: ColoredBox(color: palette.hairline),
                        ),
                        Positioned.fill(
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: v == null
                                ? 0
                                : (v / 10).clamp(0.0, 1.0),
                            child: ColoredBox(color: tone),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (v == null || note != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    v == null ? unavailable : note!,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
