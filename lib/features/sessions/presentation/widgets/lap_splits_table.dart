import 'dart:math' as math;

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
import '../../application/sector_spans.dart';
import 'lap_quality_sheet.dart';

/// Every lap's time and its time through each segment, the quickest marked.
///
/// One figure to a cell: the time where it is the segment's best, and the gap
/// to that best everywhere else. The best times lead the table as the optimal
/// lap, so nothing is said twice in a row. Segments that ran together are one
/// box across their columns, and a note under the table says why.
///
/// The lap stays put and the segments turn beside it like a carousel, always at rest on whole columns. A layout split at its
/// corners can have a dozen, and a driver reading the last one still has to
/// know which lap they are on.
class LapSplitsTable extends StatefulWidget {
  const LapSplitsTable({
    required this.laps,
    required this.segments,
    required this.onTapLap,
    this.optimal,
    super.key,
  });

  final List<StoredLap> laps;

  /// Null until it arrives, and empty on a layout with nothing to divide it.
  /// Either way the lap times stand on their own.
  final ApiSessionSegments? segments;

  /// The best segments added up. Null leaves its row out.
  final LapTime? optimal;

  /// What a tap on a lap does.
  final VoidCallback Function(StoredLap lap) onTapLap;

  @override
  State<LapSplitsTable> createState() => _LapSplitsTableState();
}

class _LapSplitsTableState extends State<LapSplitsTable> {
  /// The narrowest a segment gets. Columns share the room left over, so a
  /// whole number of them always fills it.
  static const double _minSegmentWidth = 72;

  // Inside the cells, so a row's rule and its press reach the card's edges.
  static const EdgeInsets _lapPadding = EdgeInsets.only(
    left: AppSpacing.md,
    right: AppSpacing.lg,
  );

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
    final Map<int, List<ApiLapSegment>> timed =
        widget.segments?.byLap ?? const <int, List<ApiLapSegment>>{};
    // By lap, then by segment. Segments that ran together share a span.
    final Map<int, Map<int, SectorSpan>> spans = <int, Map<int, SectorSpan>>{
      for (final StoredLap lap in widget.laps)
        lap.lapNumber: <int, SectorSpan>{
          for (final SectorSpan span in sectorSpans(
            timed[lap.lapNumber] ?? const <ApiLapSegment>[],
            count: count,
            lapMs: lap.durationMs,
          ))
            for (int i = span.first; i <= span.last; i++) i: span,
        },
    };
    final Map<int, int> best = _bestPerSegment(timed);

    // One height for every piece of a row, so the columns line up.
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double rowHeight = scaler.scale(40) + AppSpacing.lg * 2;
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
      final VoidCallback onTap = widget.onTapLap(lap);
      final Widget cell = _Cell(
        height: rowHeight,
        padding: padding,
        pressed: _pressed == lap.lapNumber,
        ruled: lap != widget.laps.last,
        child: child,
      );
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

    final LapTime? optimal = widget.optimal;
    // Washed, so the target reads apart from the laps that were driven.
    Widget optimalPiece(Widget child, {EdgeInsets padding = EdgeInsets.zero}) =>
        _Cell(
          height: rowHeight,
          padding: padding,
          color: context.palette.surfaceRaised,
          child: child,
        );

    final Widget table = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              head(
                strings.lapTimesColumnLap,
                Alignment.centerLeft,
                padding: _lapPadding,
              ),
              if (optimal != null)
                optimalPiece(
                  _LapCell(
                    time: optimal.shortLabel,
                    name: strings.sessionSummaryOptimalLap,
                    color: context.palette.ink,
                  ),
                  padding: _lapPadding,
                ),
              for (final StoredLap lap in widget.laps)
                piece(
                  lap,
                  _LapCell(
                    time: lap.duration?.shortLabel ?? '—',
                    name: _nameOf(lap, strings),
                    // Green, not the segment purple: this row is the time to
                    // beat, not a delta against one.
                    color: lap.id == bestWorst.best?.id
                        ? context.palette.success
                        : lap.quality.isClean
                        ? context.palette.ink
                        : context.palette.inkMuted,
                    marked: lap.id == bestWorst.best?.id,
                  ),
                  named: true,
                  padding: _lapPadding,
                ),
            ],
          ),
        ),
        Expanded(
          child: SizedBox(
            height:
                headHeight +
                rowHeight * (widget.laps.length + (optimal == null ? 0 : 1)),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                // Nothing to divide the lap by: the rows still run to the edge.
                if (count == 0) {
                  return Column(
                    children: <Widget>[
                      _Cell(height: headHeight, child: const SizedBox.expand()),
                      if (optimal != null)
                        optimalPiece(const SizedBox.expand()),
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
                  joined: <_Joined>[
                    for (final (int row, StoredLap lap) in widget.laps.indexed)
                      for (final SectorSpan span
                          in spans[lap.lapNumber]!.values.toSet())
                        if (span.isCombined && span.ms != null)
                          (
                            span: span,
                            top:
                                headHeight +
                                rowHeight * (row + (optimal == null ? 0 : 1)),
                            height: rowHeight,
                            child: _SegmentCell(
                              span: span,
                              bestMs: _bestThrough(span, best),
                              counts: _counts(lap),
                            ),
                          ),
                  ],
                  itemBuilder: (int i) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      head(strings.lapsSplitsSegment(i + 1), Alignment.center),
                      if (optimal != null)
                        optimalPiece(
                          _SegmentCell(
                            span: SectorSpan(
                              first: i,
                              last: i,
                              ms: best[i],
                              isTimed: true,
                            ),
                            bestMs: best[i],
                            counts: true,
                          ),
                        ),
                      for (final StoredLap lap in widget.laps)
                        piece(lap, switch (spans[lap.lapNumber]![i]!) {
                          // Drawn over the columns instead.
                          SectorSpan(isCombined: true, ms: _?) =>
                            const SizedBox.expand(),
                          final SectorSpan span => _SegmentCell(
                            span: span,
                            bestMs: best[i],
                            counts: _counts(lap),
                          ),
                        }),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
    final bool anyJoined = spans.values.any(
      (Map<int, SectorSpan> lap) =>
          lap.values.any((SectorSpan s) => s.isCombined && s.ms != null),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        RlGroup(children: <Widget>[table]),
        if (anyJoined)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              strings.lapsSplitsTogetherNote,
              style: context.typography.bodySmall?.copyWith(
                color: context.palette.inkMuted,
              ),
            ),
          ),
      ],
    );
  }

  /// "Lap 7", with why it doesn't count when it doesn't.
  static String _nameOf(StoredLap lap, AppStrings strings) => <String>[
    strings.sessionSummaryLapNumber(lap.lapNumber),
    if (!lap.quality.isClean) LapQualityCopy.label(lap.quality, strings),
  ].join(' · ');

  /// Whether a lap can hold a segment record. The laps the server's optimal
  /// lap is built from, so the marks here add up to that figure.
  static bool _counts(StoredLap lap) =>
      lap.quality.isClean && lap.isClosed && !lap.isOutLap;

  /// The best times through [span]'s segments, added up. Null when one of them
  /// has none.
  static int? _bestThrough(SectorSpan span, Map<int, int> best) {
    int sum = 0;
    for (int i = span.first; i <= span.last; i++) {
      final int? ms = best[i];
      if (ms == null) return null;
      sum += ms;
    }
    return sum;
  }

  /// Only from segments Perseus timed, never from a span.
  Map<int, int> _bestPerSegment(Map<int, List<ApiLapSegment>> timed) {
    final Map<int, int> best = <int, int>{};
    for (final StoredLap lap in widget.laps) {
      if (!_counts(lap)) continue;
      for (final ApiLapSegment s
          in timed[lap.lapNumber] ?? const <ApiLapSegment>[]) {
        final int? quickest = best[s.segmentIndex];
        if (quickest == null || s.durationMs < quickest) {
          best[s.segmentIndex] = s.durationMs;
        }
      }
    }
    return best;
  }
}

/// Segments of one lap that ran together, and where its row is.
typedef _Joined = ({SectorSpan span, double top, double height, Widget child});

/// The segment columns, [visible] at a time, coming to rest on whole ones.
class _SegmentCarousel extends StatefulWidget {
  const _SegmentCarousel({
    required this.count,
    required this.visible,
    required this.headHeight,
    required this.joined,
    required this.itemBuilder,
    super.key,
  });

  final int count;
  final int visible;
  final double headHeight;
  final List<_Joined> joined;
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
    final Widget columns = RawScrollbar(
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
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) => Stack(
        fit: StackFit.expand,
        children: <Widget>[
          columns,
          // Taps and drags belong to the cells underneath.
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, _) => Stack(
                children: <Widget>[
                  for (final _Joined joined in widget.joined)
                    ..._piecesOf(joined, constraints.maxWidth),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The box across [joined]'s columns, and its figure in the middle of
  /// whatever part of the box is on screen.
  List<Widget> _piecesOf(_Joined joined, double width) {
    final double column = width / widget.visible;
    // The first build comes before the columns are laid out.
    final double scrolled =
        _controller.hasClients && _controller.position.hasPixels
        ? _controller.offset
        : 0;
    final double left = joined.span.first * column - scrolled;
    final double right = (joined.span.last + 1) * column - scrolled;
    if (right <= 0 || left >= width) return const <Widget>[];
    // Never narrower than a column, so it slides out rather than squashing.
    final double from = math.min(math.max(left, 0), right - column);
    final double to = math.max(math.min(right, width), left + column);
    return <Widget>[
      Positioned(
        left: left,
        width: right - left,
        top: joined.top,
        height: joined.height,
        child: Container(
          margin: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            border: Border.all(color: context.palette.hairline),
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
          ),
        ),
      ),
      Positioned(
        left: from,
        width: to - from,
        top: joined.top,
        height: joined.height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Center(child: joined.child),
        ),
      ),
    ];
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
    this.color,
  });

  final double height;
  final Widget child;
  final Alignment alignment;
  final EdgeInsets padding;
  final bool pressed;
  final Color? color;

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
        color: pressed ? palette.pressWash : color,
        border: ruled
            ? Border(bottom: BorderSide(color: palette.hairline))
            : null,
      ),
      child: child,
    );
  }
}

/// A lap's time over its name.
class _LapCell extends StatelessWidget {
  const _LapCell({
    required this.time,
    required this.name,
    required this.color,
    this.marked = false,
  });

  final String time;
  final String name;
  final Color color;

  /// The session's best lap.
  final bool marked;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (marked) const RlBestMark(),
              Text(time, style: AppTypography.numeric(size: 18, color: color)),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            name,
            softWrap: false,
            style: context.typography.labelSmall?.copyWith(
              fontSize: 13,
              color: context.palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// The best time through a segment, or how far off it this lap was. For
/// segments that ran together, it also says which ones.
class _SegmentCell extends StatelessWidget {
  const _SegmentCell({
    required this.span,
    required this.bestMs,
    required this.counts,
  });

  final SectorSpan span;
  final int? bestMs;

  /// False on a lap that can't hold a record.
  final bool counts;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int? ms = span.ms;
    final int? bestMs = this.bestMs;
    final bool isBest = counts && span.isTimed && ms != null && ms == bestMs;
    final String text = switch (ms) {
      null => '—',
      // No clean lap set a best here, so there is only the time to give.
      final int own when isBest || bestMs == null => LapTime.fromMilliseconds(
        own,
      ).shortLabel,
      final int own => LapTime.fromMilliseconds(
        own,
      ).asShown.deltaLabel(LapTime.fromMilliseconds(bestMs).asShown),
    };
    final Widget figure = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (isBest) const RlBestMark(),
          Text(
            text,
            style: AppTypography.numeric(
              size: 16,
              color: isBest
                  ? palette.best
                  : (counts ? palette.ink : palette.inkMuted),
              weight: isBest ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
    if (!span.isCombined || ms == null) return figure;
    final AppStrings strings = context.strings;
    final int from = span.first + 1;
    final int to = span.last + 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        figure,
        // Two lines when only one of its columns is on screen.
        Flexible(
          child: Text(
            to - from == 1
                ? strings.lapsSplitsPair(from, to)
                : strings.lapsSplitsRun(from, to),
            textAlign: TextAlign.center,
            maxLines: 2,
            style: context.typography.labelSmall?.copyWith(
              fontSize: 13,
              height: 1.15,
              color: palette.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}
