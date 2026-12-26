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
/// The lap and its gap stay put and the segments scroll between them. A layout
/// split at its corners can have a dozen, and a driver reading the last one
/// still has to know which lap they are on.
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
  static const double _segmentWidth = 52;

  // Inside the cells, so a row's rule and its press reach the card's edges.
  static const EdgeInsets _leading = EdgeInsets.only(left: AppSpacing.md);
  static const EdgeInsets _trailing = EdgeInsets.only(
    left: AppSpacing.sm,
    right: AppSpacing.md,
  );

  /// The lap under a finger. Held here because a row is three pieces in two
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

    // One height for every piece of a row, so the three columns line up.
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double rowHeight = scaler.scale(38) + AppSpacing.sm * 2;
    final double headHeight = scaler.scale(16) + AppSpacing.sm * 2;

    final TextStyle? headStyle = context.typography.labelSmall?.copyWith(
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
                  _LapCell(lap: lap, isBest: lap.id == bestWorst.best?.id),
                  named: true,
                  padding: _leading,
                ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) =>
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    // Fills the gap when there are few, so a row's rule and
                    // its press never break in the middle.
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: IntrinsicWidth(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _Cell(
                            height: headHeight,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: <Widget>[
                                for (int i = 0; i < count; i++)
                                  SizedBox(
                                    width: scaler.scale(_segmentWidth),
                                    child: Text(
                                      strings.lapsSplitsSegment(i + 1),
                                      textAlign: TextAlign.end,
                                      style: headStyle,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          for (final StoredLap lap in widget.laps)
                            piece(
                              lap,
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: <Widget>[
                                  for (int i = 0; i < count; i++)
                                    SizedBox(
                                      width: scaler.scale(_segmentWidth),
                                      child: _SegmentCell(
                                        ms: times[lap.lapNumber]?[i],
                                        bestMs: best[i],
                                        counts: _counts(lap),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
        ),
        IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              head(
                strings.lapTimesColumnDelta,
                Alignment.centerRight,
                padding: _trailing,
              ),
              for (final StoredLap lap in widget.laps)
                piece(
                  lap,
                  _GapCell(lap: lap, best: bestWorst.best),
                  padding: _trailing,
                ),
            ],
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
  const _LapCell({required this.lap, required this.isBest});

  static const double numberWidth = 30;

  final StoredLap lap;
  final bool isBest;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    // A lap that isn't clean is dimmed and named. `unclassified` is dimmed
    // too: it has not been judged, and letting it read as clean would launder
    // every session recorded before the classifier existed.
    final bool isClean = lap.quality.isClean;
    return Row(
      children: <Widget>[
        SizedBox(
          width: numberWidth,
          child: Text(
            '${lap.lapNumber}',
            softWrap: false,
            style: context.typography.bodyMedium?.copyWith(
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
                    size: 15,
                    color: isBest
                        ? palette.success
                        : (isClean ? palette.ink : palette.inkMuted),
                  ),
                ),
              ],
            ),
            if (!isClean)
              Text(
                LapQualityCopy.label(lap.quality, context.strings),
                style: context.typography.labelSmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
          ],
        ),
      ],
    );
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
                    size: 13,
                    color: isBest
                        ? palette.best
                        : (counts ? palette.ink : palette.inkMuted),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (counts && ms != null && bestMs != null && !isBest)
          Text(
            LapTime.fromMilliseconds(
              ms,
            ).deltaLabel(LapTime.fromMilliseconds(bestMs)),
            style: AppTypography.numeric(
              size: 11,
              color: palette.inkMuted,
              weight: FontWeight.w400,
            ),
          ),
      ],
    );
  }
}

class _GapCell extends StatelessWidget {
  const _GapCell({required this.lap, required this.best});

  final StoredLap lap;
  final StoredLap? best;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int? lapMs = lap.durationMs;
    final int? bestMs = best?.durationMs;
    // Not for the best lap itself, nor for an out or in lap, which no one
    // races, nor for a lap quicker than the best clean one, which cut the
    // course: that gap is noise.
    final int? gapMs =
        lap.id != best?.id &&
            !lap.isEdge &&
            lap.isClosed &&
            lapMs != null &&
            bestMs != null &&
            lapMs >= bestMs
        ? lapMs - bestMs
        : null;
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        gapMs == null ? '—' : '+${(gapMs / 1000).toStringAsFixed(3)}',
        softWrap: false,
        style: AppTypography.numeric(
          size: 13,
          // Red from 1.5%.
          color: gapMs == null
              ? palette.inkMuted
              : (gapMs / bestMs! >= 0.015 ? palette.danger : palette.ink),
        ),
      ),
    );
  }
}
