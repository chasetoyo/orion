import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_haptics.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/units/lap_time.dart';
import '../../../../core/units/measurement_labels.dart';
import '../../../../l10n/generated/app_strings.dart';

/// One line of [LapSplitsTable] — a lap, or the ideal assembled from all of
/// them.
@immutable
class LapSplitRow {
  const LapSplitRow({
    required this.label,
    required this.total,
    required this.segmentMs,
    this.lapNumber,
    this.delta,
    this.isBest = false,
    this.isWorst = false,
    this.isClean = true,
    this.isIdeal = false,
  });

  /// What sits in the number column: the lap number, `OUT`, or `Ideal`.
  final String label;

  final LapTime? total;

  /// One entry per segment column, null where this lap has no time through
  /// that segment — a missed crossing, or a lap the matrix doesn't cover.
  final List<int?> segmentMs;

  /// Null on the ideal row, which is not a lap and leads nowhere.
  final int? lapNumber;

  final String? delta;
  final bool isBest;
  final bool isWorst;
  final bool isClean;

  /// Draws every cell as a record rather than comparing each against one: the
  /// ideal row *is* the set of quickest times, so marking them individually
  /// would be a tautology drawn twenty times.
  final bool isIdeal;
}

/// Every lap's time, segment by segment, with the quickest through each marked.
///
/// **The lap column is frozen and the segments scroll under it.** A layout
/// without split lines is segmented at the midpoints between its corners — one
/// corner each — so a session can arrive here with fifteen columns, and a
/// driver reading segment eleven still has to know which lap they are on.
///
/// **Purple is the segment record**, per the product spec: nothing has been
/// quicker through here. The lap's own total takes green when it is the
/// session's fastest, because in a column of lap times that row is the time to
/// beat rather than a delta against one.
///
/// Press state is held here rather than by an [RlPressable] per cell: a row is
/// two widgets in two different scroll spaces, and a highlight that lit only
/// the half under the finger would read as two controls instead of one.
class LapSplitsTable extends StatefulWidget {
  const LapSplitsTable({
    required this.rows,
    required this.segmentCount,
    required this.bestSegmentMs,
    this.onTapLap,
    super.key,
  });

  final List<LapSplitRow> rows;

  /// How many segment columns to draw. Zero on a layout with no geometry to
  /// divide on, which leaves the table a plain lap list rather than an empty
  /// grid.
  final int segmentCount;

  /// The quickest time through each segment index. A cell matching it is the
  /// session record there.
  final List<int?> bestSegmentMs;

  final ValueChanged<int>? onTapLap;

  /// Sized so a three-segment layout — the common case, since that is what a
  /// set of authored split lines produces — lands inside a phone's width with
  /// nothing to scroll. A corner-derived segmentation runs to a dozen columns
  /// and scrolls, which is exactly why the lap column is frozen.
  static const double _labelWidth = 40;
  static const double _timeWidth = 58;
  static const double _segmentWidth = 54;
  static const double _deltaWidth = 50;
  static const double _rowHeight = 34;
  static const double _gap = AppSpacing.sm;

  /// Tighter than [_gap]: segment columns are one series and read as a group,
  /// where the lap and its total are two separate facts.
  static const double _columnGap = AppSpacing.xs + 2;

  @override
  State<LapSplitsTable> createState() => _LapSplitsTableState();
}

class _LapSplitsTableState extends State<LapSplitsTable> {
  int? _pressed;

  void _setPressed(int? lapNumber) {
    if (_pressed == lapNumber) return;
    setState(() => _pressed = lapNumber);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _HeadingRow(
              children: <Widget>[
                _Heading(
                  label: strings.sessionSummaryLapColumnLap,
                  width: LapSplitsTable._labelWidth,
                ),
                const SizedBox(width: LapSplitsTable._gap),
                _Heading(
                  label: strings.sessionSummaryLapColumnTime,
                  width: LapSplitsTable._timeWidth,
                ),
              ],
            ),
            for (final LapSplitRow row in widget.rows) ...<Widget>[
              // Air rather than a rule: the two halves of a row sit in
              // different boxes, and a rule drawn across both would break at
              // the gutter between them.
              if (row.isIdeal) const SizedBox(height: AppSpacing.sm),
              _wrap(row, _FrozenCell(row: row)),
            ],
          ],
        ),
        const SizedBox(width: LapSplitsTable._gap),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _HeadingRow(
                  children: <Widget>[
                    for (int i = 0; i < widget.segmentCount; i++) ...<Widget>[
                      _Heading(
                        label: strings.lapsSplitsSegment(i + 1),
                        width: LapSplitsTable._segmentWidth,
                        alignment: Alignment.centerRight,
                      ),
                      const SizedBox(width: LapSplitsTable._columnGap),
                    ],
                    _Heading(
                      label: strings.sessionSummaryLapColumnDelta,
                      width: LapSplitsTable._deltaWidth,
                      alignment: Alignment.centerRight,
                    ),
                  ],
                ),
                for (final LapSplitRow row in widget.rows) ...<Widget>[
                  if (row.isIdeal) const SizedBox(height: AppSpacing.sm),
                  _wrap(
                    row,
                    _SegmentCells(
                      row: row,
                      segmentCount: widget.segmentCount,
                      bestSegmentMs: widget.bestSegmentMs,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// One half of a row, made to press and light with the other half.
  Widget _wrap(LapSplitRow row, Widget child) {
    final int? lapNumber = row.lapNumber;
    final Widget lit = _PressWash(
      pressed: lapNumber != null && _pressed == lapNumber,
      child: child,
    );
    if (lapNumber == null || widget.onTapLap == null) return lit;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (TapDownDetails _) {
        AppHaptics.selection();
        _setPressed(lapNumber);
      },
      onTapUp: (TapUpDetails _) => _setPressed(null),
      onTapCancel: () => _setPressed(null),
      onTap: () => widget.onTapLap!(lapNumber),
      child: lit,
    );
  }
}

/// The wash a held row takes, painted behind the cell's own text.
class _PressWash extends StatelessWidget {
  const _PressWash({required this.pressed, required this.child});

  final bool pressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: pressed
          ? context.palette.ink.withValues(alpha: 0.05)
          : Colors.transparent,
      child: child,
    );
  }
}

class _HeadingRow extends StatelessWidget {
  const _HeadingRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({
    required this.label,
    required this.width,
    this.alignment = Alignment.centerLeft,
  });

  final String label;
  final double width;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Align(
        alignment: alignment,
        child: Text(
          label.toUpperCase(),
          softWrap: false,
          overflow: TextOverflow.clip,
          style: context.typography.labelSmall?.copyWith(
            color: context.palette.inkFaint,
          ),
        ),
      ),
    );
  }
}

/// The lap number and its total — the half that never scrolls away.
class _FrozenCell extends StatelessWidget {
  const _FrozenCell({required this.row});

  final LapSplitRow row;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return SizedBox(
      height: LapSplitsTable._rowHeight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: LapSplitsTable._labelWidth,
            child: Text(
              row.label,
              softWrap: false,
              overflow: TextOverflow.clip,
              style: context.typography.bodyMedium?.copyWith(
                color: row.isIdeal ? palette.best : palette.ink,
              ),
            ),
          ),
          const SizedBox(width: LapSplitsTable._gap),
          SizedBox(
            width: LapSplitsTable._timeWidth,
            child: Text(
              row.total?.label ?? '—',
              style: AppTypography.numeric(
                size: 13,
                color: _totalTone(palette, row),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Color _totalTone(AppPalette palette, LapSplitRow row) {
    if (row.isIdeal) return palette.best;
    if (row.isBest) return palette.success;
    if (!row.isClean) return palette.inkFaint;
    return palette.ink;
  }
}

/// The segment times and the delta, in the half that scrolls.
class _SegmentCells extends StatelessWidget {
  const _SegmentCells({
    required this.row,
    required this.segmentCount,
    required this.bestSegmentMs,
  });

  final LapSplitRow row;
  final int segmentCount;
  final List<int?> bestSegmentMs;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return SizedBox(
      height: LapSplitsTable._rowHeight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < segmentCount; i++) ...<Widget>[
            SizedBox(
              width: LapSplitsTable._segmentWidth,
              child: Text(
                _cellLabel(i),
                textAlign: TextAlign.right,
                style: AppTypography.numeric(
                  size: 12,
                  color: _cellTone(palette, i),
                ),
              ),
            ),
            const SizedBox(width: LapSplitsTable._columnGap),
          ],
          SizedBox(
            width: LapSplitsTable._deltaWidth,
            child: Text(
              row.delta ?? '',
              textAlign: TextAlign.right,
              style: context.typography.labelMedium?.copyWith(
                color: row.isWorst ? palette.danger : palette.inkFaint,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _cellLabel(int index) {
    final int? ms = index < row.segmentMs.length ? row.segmentMs[index] : null;
    return ms == null ? '—' : LapTime.fromMilliseconds(ms).label;
  }

  Color _cellTone(AppPalette palette, int index) {
    final int? ms = index < row.segmentMs.length ? row.segmentMs[index] : null;
    if (ms == null) return palette.inkFaint;
    if (row.isIdeal) return palette.best;
    final int? best = index < bestSegmentMs.length
        ? bestSegmentMs[index]
        : null;
    if (best != null && ms == best) return palette.best;
    return row.isClean ? palette.inkMuted : palette.inkFaint;
  }
}
