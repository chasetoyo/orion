import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_haptics.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/session_analysis.dart';
import '../../../../services/database/stored_session.dart';
import '../../../../widgets/rl_best_mark.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../application/lap_analysis.dart';
import 'lap_quality_sheet.dart';

/// Every lap's time and its time through each segment, the quickest marked.
///
/// The lap stays put, its gap under its time, and the segments turn beside it
/// like a carousel, always at rest on whole columns. A layout split at its
/// corners can have a dozen, and a driver reading the last one still has to
/// know which lap they are on.
class LapSplitsTable extends StatefulWidget {
  const LapSplitsTable({
    required this.laps,
    required this.segments,
    required this.onTapLap,
    super.key,
  });

  final List<StoredLap> laps;

  /// Null until it arrives, and empty on a layout with nothing to divide it.
  /// Either way the lap times stand on their own.
  final ApiSessionSegments? segments;

  /// What a tap on a lap does, or null for a lap with nothing behind it.
  final VoidCallback? Function(StoredLap lap) onTapLap;

  @override
  State<LapSplitsTable> createState() => _LapSplitsTableState();
}

class _LapSplitsTableState extends State<LapSplitsTable> {
  /// The narrowest a segment gets. Columns share the room left over, so a
  /// whole number of them always fills it.
  static const double _minSegmentWidth = 72;

  // Inside the cells, so a row's rule and its press reach the card's edges.
  static const EdgeInsets _leading = EdgeInsets.only(left: AppSpacing.md);
  static const EdgeInsets _lapPadding = EdgeInsets.only(
    left: AppSpacing.md,
    right: AppSpacing.lg,
  );
  static const EdgeInsets _trailing = EdgeInsets.only(right: AppSpacing.md);

  /// The lap under a finger. Held here because a row is several pieces in two
  /// scroll spaces, and all of them have to light together.
  int? _pressed;

  void _press(int? lapNumber) {
    if (_pressed != lapNumber) setState(() => _pressed = lapNumber);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final BestAndWorstLap bestWorst = LapAnalysis.bestAndWorstLap(widget.laps);
    final int count = widget.segments?.segmentCount ?? 0;
    final Map<int, Map<int, int>> times = <int, Map<int, int>>{
      for (final MapEntry<int, List<ApiLapSegment>> lap
          in (widget.segments?.byLap ?? const <int, List<ApiLapSegment>>{})
              .entries)
        lap.key: <int, int>{
          for (final ApiLapSegment s in lap.value) s.segmentIndex: s.durationMs,
        },
    };
    final Map<int, int> best = _bestPerSegment(times);

    // One height for every piece of a row, so the columns line up.
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double rowHeight = scaler.scale(40) + AppSpacing.md * 2;
    final double headHeight = scaler.scale(18) + AppSpacing.md * 2;

    final TextStyle? headStyle = context.typography.labelSmall?.copyWith(
      fontSize: 14,
      color: context.palette.inkMuted,
    );
    Widget head(
      String label,
      Alignment alignment, {
      EdgeInsets padding = EdgeInsets.zero,
    }) => _Cell(
      height: headHeight,
      alignment: alignment,
      padding: padding,
      child: Text(label, softWrap: false, style: headStyle),
    );

    Widget piece(
      StoredLap lap,
      Widget child, {
      bool named = false,
      EdgeInsets padding = EdgeInsets.zero,
    }) {
      final VoidCallback? onTap = widget.onTapLap(lap);
      final Widget cell = _Cell(
        height: rowHeight,
        padding: padding,
        pressed: _pressed == lap.lapNumber,
        ruled: lap != widget.laps.last,
        child: child,
      );
      if (onTap == null) return cell;
      return Semantics(
        button: named,
        label: named ? strings.sessionSummaryLapNumber(lap.lapNumber) : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: !named,
          onTapDown: (_) {
            AppHaptics.selection();
            _press(lap.lapNumber);
          },
          onTapUp: (_) => _press(null),
          onTapCancel: () => _press(null),
          onTap: onTap,
          child: cell,
        ),
      );
    }

    final Widget table = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  SizedBox(
                    width: _LapCell.numberWidth + _leading.left,
                    child: head(
                      strings.lapTimesColumnLap,
                      Alignment.centerLeft,
                      padding: _leading,
                    ),
                  ),
                  Expanded(
                    child: head(
                      strings.lapTimesColumnTime,
                      Alignment.centerLeft,
                    ),
                  ),
                ],
              ),
              for (final StoredLap lap in widget.laps)
                piece(
                  lap,
                  _LapCell(lap: lap, best: bestWorst.best),
                  named: true,
                  padding: _lapPadding,
                ),
            ],
          ),
        ),
        Expanded(
          child: SizedBox(
            height: headHeight + rowHeight * widget.laps.length,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                // Nothing to divide the lap by: the rows still run to the edge.
                if (count == 0) {
                  return Column(
                    children: <Widget>[
                      _Cell(height: headHeight, child: const SizedBox.expand()),
                      for (final StoredLap lap in widget.laps)
                        piece(lap, const SizedBox.expand()),
                    ],
                  );
                }
                final int fits =
                    constraints.maxWidth ~/ scaler.scale(_minSegmentWidth);
                final int visible = fits.clamp(1, count);
                return _SegmentCarousel(
                  // A controller's fraction is fixed, so a turn of the phone
                  // needs a new one.
                  key: ValueKey<int>(visible),
                  count: count,
                  visible: visible,
                  headHeight: headHeight,
                  itemBuilder: (int i) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      head(
                        strings.lapsSplitsSegment(i + 1),
                        Alignment.centerRight,
                        padding: _trailing,
                      ),
                      for (final StoredLap lap in widget.laps)
                        piece(
                          lap,
                          _SegmentCell(
                            ms: times[lap.lapNumber]?[i],
                            bestMs: best[i],
                            counts: _counts(lap),
                          ),
                          padding: _trailing,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
    return RlGroup(children: <Widget>[table]);
  }

  /// Whether a lap can hold a segment record. The laps the server's optimal
  /// lap is built from, so the marks here add up to that figure.
  static bool _counts(StoredLap lap) =>
      lap.quality.isClean && lap.isClosed && !lap.isOutLap;

  Map<int, int> _bestPerSegment(Map<int, Map<int, int>> times) {
    final Map<int, int> best = <int, int>{};
    for (final StoredLap lap in widget.laps) {
      if (!_counts(lap)) continue;
      times[lap.lapNumber]?.forEach((int index, int ms) {
        if (ms < (best[index] ?? ms + 1)) best[index] = ms;
      });
    }
    return best;
  }
}

/// The segment columns, [visible] at a time, coming to rest on whole ones.
class _SegmentCarousel extends StatefulWidget {
  const _SegmentCarousel({
    required this.count,
    required this.visible,
    required this.headHeight,
    required this.itemBuilder,
    super.key,
  });

  final int count;
  final int visible;
  final double headHeight;
  final Widget Function(int index) itemBuilder;

  @override
  State<_SegmentCarousel> createState() => _SegmentCarouselState();
}

class _SegmentCarouselState extends State<_SegmentCarousel> {
  static const double _thumb = 3;

  late final PageController _controller = PageController(
    viewportFraction: 1 / widget.visible,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Whole columns leave none peeking in from the edge, so the bar under the
    // headings is what says there are more. It draws nothing when all fit.
    return RawScrollbar(
      controller: _controller,
      thumbVisibility: true,
      interactive: false,
      scrollbarOrientation: ScrollbarOrientation.top,
      padding: EdgeInsets.only(top: widget.headHeight - _thumb),
      thickness: _thumb,
      radius: const Radius.circular(AppRadii.xs),
      thumbColor: context.palette.inkFaint,
      child: PageView.builder(
        controller: _controller,
        padEnds: false,
        itemCount: widget.count,
        itemBuilder: (BuildContext context, int index) =>
            widget.itemBuilder(index),
      ),
    );
  }
}

/// One piece of a row: its height, its rule, and the wash of a held lap.
class _Cell extends StatelessWidget {
  const _Cell({
    required this.height,
    required this.child,
    this.alignment = Alignment.center,
    this.padding = EdgeInsets.zero,
    this.pressed = false,
    this.ruled = true,
  });

  final double height;
  final Widget child;
  final Alignment alignment;
  final EdgeInsets padding;
  final bool pressed;

  /// Off on the last row, which ends on the card's own edge.
  final bool ruled;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      height: height,
      alignment: alignment,
      padding: padding,
      decoration: BoxDecoration(
        color: pressed ? palette.pressWash : null,
        border: ruled
            ? Border(bottom: BorderSide(color: palette.hairline))
            : null,
      ),
      child: child,
    );
  }
}

class _LapCell extends StatelessWidget {
  const _LapCell({required this.lap, required this.best});

  static const double numberWidth = 32;

  final StoredLap lap;
  final StoredLap? best;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    // A lap that isn't clean is dimmed and named. `unclassified` is dimmed
    // too: it has not been judged, and letting it read as clean would launder
    // every session recorded before the classifier existed.
    final bool isClean = lap.quality.isClean;
    final bool isBest = lap.id == best?.id;
    final int? gapMs = _gapMs;
    return Row(
      children: <Widget>[
        SizedBox(
          width: numberWidth,
          child: Text(
            '${lap.lapNumber}',
            softWrap: false,
            style: context.typography.bodyMedium?.copyWith(
              fontSize: 17,
              color: palette.inkMuted,
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (isBest) const RlBestMark(),
                Text(
                  lap.duration?.label ?? '—',
                  // Green, not the segment purple: this row is the time to
                  // beat, not a delta against one.
                  style: AppTypography.numeric(
                    size: 18,
                    color: isBest
                        ? palette.success
                        : (isClean ? palette.ink : palette.inkMuted),
                  ),
                ),
              ],
            ),
            // Why it doesn't count, or how far off it was.
            if (!isClean) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                LapQualityCopy.label(lap.quality, context.strings),
                style: context.typography.labelSmall?.copyWith(
                  fontSize: 13,
                  color: palette.inkMuted,
                ),
              ),
            ] else if (gapMs != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '+${(gapMs / 1000).toStringAsFixed(3)}',
                style: AppTypography.numeric(
                  size: 14,
                  // Red from 1.5%.
                  color: gapMs / best!.durationMs! >= 0.015
                      ? palette.danger
                      : palette.inkMuted,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// Not for the best lap itself, nor for an out or in lap, which no one
  /// races.
  int? get _gapMs {
    final int? lapMs = lap.durationMs;
    final int? bestMs = best?.durationMs;
    if (lap.id == best?.id || lap.isEdge || !lap.isClosed) return null;
    if (lapMs == null || bestMs == null || lapMs < bestMs) return null;
    return lapMs - bestMs;
  }
}

/// A lap's time through one segment, over its gap to the quickest there.
class _SegmentCell extends StatelessWidget {
  const _SegmentCell({
    required this.ms,
    required this.bestMs,
    required this.counts,
  });

  final int? ms;
  final int? bestMs;

  /// False on a lap that can't hold a record, so its gap is noise.
  final bool counts;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int? ms = this.ms;
    final int? bestMs = this.bestMs;
    final bool isBest = counts && ms != null && ms == bestMs;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (isBest) const RlBestMark(),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  ms == null ? '—' : LapTime.fromMilliseconds(ms).label,
                  style: AppTypography.numeric(
                    size: 16,
                    color: isBest
                        ? palette.best
                        : (counts ? palette.ink : palette.inkMuted),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (counts && ms != null && bestMs != null && !isBest) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Text(
            LapTime.fromMilliseconds(
              ms,
            ).deltaLabel(LapTime.fromMilliseconds(bestMs)),
            style: AppTypography.numeric(
              size: 14,
              color: palette.inkMuted,
              weight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}
