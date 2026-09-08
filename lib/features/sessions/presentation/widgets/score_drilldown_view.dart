import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/score_drilldown.dart';

/// The shape every score drilldown shares: a headline that *is* the score, a
/// stack of blocks led by the chart it was measured from, and one line of
/// context at the bottom.
///
/// One component with five configurations rather than five screens, so a driver
/// learns the layout once and the next score they open is already familiar.
/// What varies between them is the contents of [blocks] — a lap strip, a
/// friction circle, three bars — not the frame around it.
///
/// **[headline] is a formatted string, not a number.** Two of these figures are
/// not on the same scale: the four sub-scores are 0–10 to one decimal, and
/// confidence is 0–1 to two. Formatting here would mean one rule applied to
/// both, and the sub-scores would come out as percentages or the confidence as
/// a score out of ten — the two mistakes the spec names first. Null renders
/// nothing at all rather than a dash, because a screen explaining why a score
/// is missing should not put a fake figure at the top of that explanation.
class ScoreDrilldownView extends StatelessWidget {
  const ScoreDrilldownView({
    required this.drilldown,
    required this.blocks,
    this.headline,
    this.headlineTone,
    this.subtitle,
    this.contextChip,
    super.key,
  });

  /// Which of the five this is. The heading and the closing paragraph come
  /// from it, so the two lines every screen would otherwise repeat are written
  /// once and cannot drift into five slightly different names for one score.
  final ScoreDrilldown drilldown;

  /// The figure, already formatted for its own scale.
  final String? headline;

  /// The band [headline] falls in. Null leaves it in body ink, which is what
  /// a figure with no verdict attached to it should look like.
  final Color? headlineTone;

  /// One line under the headline, in a driver's units — "±0.42s around
  /// 1:32.6", never the dimensionless input the score curve actually ate.
  final String? subtitle;

  /// The hero chart first, then whatever that score has to add. Separated by a
  /// consistent gap here so no block has to know what sits above it.
  final List<Widget> blocks;

  /// What the figure was measured against, or how much to trust it. Always
  /// present on a screen that has a figure at all.
  final String? contextChip;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppStrings strings = context.strings;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.lg,
        AppSpacing.gutter,
        AppSpacing.xxxl,
      ),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Flexible(
              child: Text(
                drilldown.title(strings),
                style: context.typography.titleLarge?.copyWith(
                  color: palette.ink,
                ),
              ),
            ),
            if (headline case final String headline) ...<Widget>[
              const SizedBox(width: AppSpacing.md),
              Text(
                headline,
                style: AppTypography.numeric(
                  size: 30,
                  color: headlineTone ?? palette.ink,
                ),
              ),
            ],
          ],
        ),
        if (subtitle case final String subtitle) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ],
        for (final Widget block in blocks) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          block,
        ],
        // What the figure measures, last: a driver who came here for the chart
        // has already had their answer, and one who wants to know what the
        // number means finds the paragraph where the reading ends rather than
        // between them and the picture.
        const SizedBox(height: AppSpacing.xl),
        Text(
          drilldown.infoBody(strings),
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkFaint,
          ),
        ),
        if (contextChip case final String chip) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          _ContextChip(text: chip),
        ],
      ],
    );
  }
}

/// The one line of context, in a band rather than a pill.
///
/// A pill would be the obvious reading of "chip", and it is the wrong control:
/// every one of these is a sentence — what the benchmark was, how many laps
/// backed the ranking, why the figure should be discounted — and a sentence in
/// a pill either truncates or turns into a lozenge the width of the screen.
class _ContextChip extends StatelessWidget {
  const _ContextChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
        border: Border.all(color: palette.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.straighten_rounded, size: 15, color: palette.inkFaint),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: context.typography.bodySmall?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A named place and a number: the whole of the "how do I improve" answer.
///
/// Never prose. `T3 · 4 mph down` changes the next lap; a paragraph about
/// trail braking does not, and twelve of them is a spreadsheet nobody
/// practices from.
@immutable
class DrilldownPlace {
  const DrilldownPlace({
    required this.label,
    required this.magnitude,
    this.detail,
    this.onTap,
  });

  /// The place — "Sector 4", "Corner 3".
  final String label;

  /// The number, in whichever unit the screen ranks in. Consistency swings in
  /// seconds, Pace's corners in mph; they are deliberately not converted into
  /// each other.
  final String magnitude;

  /// The second line — which laps back the claim, or which two to overlay.
  final String? detail;

  /// Opens the lap overlay for this place. Null leaves the row inert rather
  /// than tappable-but-dead: the overlay needs two different laps to draw, and
  /// a row that opens a flat line is worse than one that does not move.
  final VoidCallback? onTap;
}

/// At most three of them, under a heading.
///
/// The cap is the product decision, enforced here rather than trusted to five
/// call sites: a ranked list of twelve is a table, and a driver leaves the
/// screen having decided to work on nothing.
class DrilldownPlaces extends StatelessWidget {
  const DrilldownPlaces({
    required this.header,
    required this.places,
    this.emptyBody,
    super.key,
  });

  final String header;
  final List<DrilldownPlace> places;

  /// Shown instead of the rows when there is nothing to rank — a layout with
  /// no segments, or a session that predates the field the ranking sorts on.
  final String? emptyBody;

  static const int maxPlaces = 3;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          header.toUpperCase(),
          style: context.typography.labelSmall?.copyWith(
            color: palette.inkFaint,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (places.isEmpty)
          Text(
            emptyBody ?? '',
            style: context.typography.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          )
        else
          for (final DrilldownPlace place in places.take(maxPlaces))
            _PlaceRow(place: place),
      ],
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.place});

  final DrilldownPlace place;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  place.label,
                  style: context.typography.bodyLarge?.copyWith(
                    color: palette.ink,
                  ),
                ),
                if (place.detail case final String detail) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    detail,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            place.magnitude,
            style: AppTypography.numeric(size: 16, color: palette.ink),
          ),
          if (place.onTap != null) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.inkFaint,
            ),
          ],
        ],
      ),
    );

    if (place.onTap == null) return row;
    return RlPressable(
      onPressed: place.onTap,
      scale: 0.99,
      semanticLabel: place.label,
      child: row,
    );
  }
}

/// A block with its own small heading — the second and third sections of a
/// drilldown, which are not ranked lists and not the hero.
class DrilldownBlock extends StatelessWidget {
  const DrilldownBlock({required this.header, required this.child, super.key});

  final String header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          header.toUpperCase(),
          style: context.typography.labelSmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}
