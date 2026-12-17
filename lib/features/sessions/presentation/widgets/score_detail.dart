import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_scoring.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../../widgets/rl_score_chip.dart';
import '../../application/score_display.dart';
import '../../application/score_facts.dart';
import '../../application/score_notes.dart';
import '../../application/sessions_providers.dart';
import '../score_drilldown_screen.dart';
import '../score_drilldowns/drilldown_parts.dart';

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
        _Overall(
          summary: summary,
          previous: ref.watch(previousOverallProvider(sessionId)),
        ),
        const SizedBox(height: AppSpacing.sm + AppSpacing.xxs),
        for (final SessionScore score in SessionScore.subScores)
          _ScoreRow(
            label: ScoreDisplay.label(score, strings),
            value: summary.score(score),
            note: ScoreNotes.of(strings, score, summary, facts),
            onTap: () => Navigator.of(
              context,
            ).push(ScoreDrilldownScreen.route(sessionId, score)),
            unavailable: ScoreDisplay.explainOrDefault(
              score,
              summary.scoreReasons,
              strings,
            ),
          ),
      ],
    );
  }
}

class _Overall extends StatelessWidget {
  const _Overall({required this.summary, required this.previous});

  final StoredSessionSummary summary;

  /// The overall from the last visit to this layout, when there was one.
  final double? previous;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final double? overall = summary.scoreOverall;
    final String headline = scoreHeadline(strings, summary);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sheet)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg + AppSpacing.xxs),
        child: Row(
          children: <Widget>[
            ScoreRing(value: overall),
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
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          headline,
                          style: context.typography.titleMedium?.copyWith(
                            fontSize: 18,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (previous case final double before)
                          ScoreSinceLastVisit(delta: overall - before),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one-line verdict on a session's score, e.g. "Quick, not consistent":
/// its strongest trait against its weakest.
String scoreHeadline(AppStrings strings, StoredSessionSummary summary) {
  final ({SessionScore strongest, SessionScore weakest})? contrast =
      scoreContrast(summary);
  if (contrast == null) return strings.scoreHeadlineEven;

  String trait(SessionScore score) => switch (score) {
    SessionScore.pace => strings.scoreTraitPace,
    SessionScore.consistency => strings.scoreTraitConsistency,
    SessionScore.control => strings.scoreTraitControl,
    SessionScore.improvement => strings.scoreTraitImprovement,
    SessionScore.overall => '',
  };

  final String strong = trait(contrast.strongest);
  return strings.scoreHeadline(
    strong.isEmpty
        ? strong
        : '${strong[0].toUpperCase()}${strong.substring(1)}',
    trait(contrast.weakest),
  );
}

/// "↗ 0.6 since your last visit": which way the overall moved, and by how
/// much, against the previous scored session at this layout.
class ScoreSinceLastVisit extends StatelessWidget {
  const ScoreSinceLastVisit({required this.delta, super.key});

  final double delta;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool up = delta >= 0;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          // The straight arrow turned a quarter, so the direction reads as a
          // trend rather than a sort order.
          Transform.rotate(
            angle: up ? math.pi / 4 : -math.pi / 4,
            child: RlGlyph(
              up ? RlGlyphs.arrowUp : RlGlyphs.arrowDown,
              size: 14,
              color: up ? palette.scoreHigh : palette.scoreLow,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              context.strings.scoreSinceLastVisit(
                delta.abs().toStringAsFixed(1),
              ),
              style: context.typography.bodyMedium?.copyWith(
                fontSize: 14,
                color: palette.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ScoreRing extends StatelessWidget {
  const ScoreRing({
    required this.value,
    this.dimension = 68,
    this.stroke = 6,
    this.numeralSize = 22,
    this.color,
    super.key,
  });

  final double? value;
  final double dimension;
  final double stroke;
  final double numeralSize;

  /// One colour for every value, in place of the score chip's bands.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: ScoreRingPainter(
          stroke: stroke,
          fraction: v == null ? 0 : (v / 10).clamp(0.0, 1.0),
          color: v == null
              ? palette.hairline
              : color ?? RlScoreChip.tone(palette, v),
          track: palette.hairline,
        ),
        child: Center(
          child: Text(
            v == null ? '—' : v.toStringAsFixed(1),
            style: AppTypography.numeric(
              size: numeralSize,
              color: palette.ink,
              weight: dimension > 80 ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class ScoreRingPainter extends CustomPainter {
  const ScoreRingPainter({
    required this.stroke,
    required this.fraction,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Color color;
  final Color track;

  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = (Offset.zero & size).deflate(stroke / 2);
    final Paint base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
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
  bool shouldRepaint(ScoreRingPainter old) =>
      old.stroke != stroke ||
      old.fraction != fraction ||
      old.color != color ||
      old.track != track;
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.label,
    required this.value,
    required this.note,
    required this.unavailable,
    required this.onTap,
  });

  final String label;
  final double? value;
  final String? note;
  final String unavailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double? v = value;

    // Tappable even when unscored: the drilldown explains, at more length
    // than this row has room for, what would make the figure appear.
    return RlPressable(
      onPressed: onTap,
      highlight: palette.pressWash,
      highlightRadius: AppRadii.md,
      semanticLabel: context.strings.scoreDrilldownOpen(
        label,
        v == null ? unavailable : v.toStringAsFixed(1),
      ),
      child: Container(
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
                        child: Text(
                          label,
                          style: DrilldownText.rowLabel(context),
                        ),
                      ),
                      Text(
                        v == null ? '—' : v.toStringAsFixed(1),
                        style: AppTypography.numeric(
                          size: 17,
                          color: palette.ink,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
                  DrilldownBar(value: v),
                  if (v == null || note != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs + AppSpacing.xxs),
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
            const SizedBox(width: AppSpacing.md),
            RlGlyph(RlGlyphs.chevronRight, size: 16, color: palette.inkMuted),
          ],
        ),
      ),
    );
  }
}
