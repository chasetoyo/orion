import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import 'rl_button.dart';
import 'rl_sheet.dart';

/// One column of a spinner.
@immutable
class RlSpinnerColumn {
  const RlSpinnerColumn({
    required this.labels,
    this.details,
    this.heading,
    this.suffix,
    this.flex = 1,
    this.alignment = Alignment.center,
  });

  /// The values, already formatted for display.
  final List<String> labels;

  /// A second, quieter line under each label — a lap's time under its number.
  /// Same length as [labels]. Any column having them makes every row taller.
  final List<String>? details;

  /// Names the column, above its wheel.
  final String? heading;

  /// A fixed unit shown beside the selected row — "ft", "lb", "cm".
  final String? suffix;

  final int flex;
  final Alignment alignment;
}

/// A single scrolling wheel.
///
/// [ListWheelScrollView] with [FixedExtentScrollPhysics] gives the fling
/// momentum and the snap to a whole item; what's added here is the
/// palette, the perspective tuning, and a selection tick so the wheel is
/// felt as well as seen.
class RlSpinner extends StatefulWidget {
  const RlSpinner({
    required this.column,
    required this.controller,
    required this.onSelected,
    this.itemExtent = defaultExtent,
    super.key,
  });

  final RlSpinnerColumn column;
  final FixedExtentScrollController controller;
  final ValueChanged<int> onSelected;

  /// Height of one row. Also the height of the selection band.
  final double itemExtent;

  static const double defaultExtent = 44;

  /// For a row carrying a second line.
  static const double detailedExtent = 60;

  /// Shows five rows: the selection plus two either side.
  static const int visibleRows = 5;

  /// Shared with `_Column`, which measures labels at this size to work out how
  /// wide a suffixed wheel needs to be.
  static const double _fontSize = 21;

  static TextStyle _labelStyle(BuildContext context) =>
      AppTypography.numeric(size: _fontSize, color: context.palette.ink);

  @override
  State<RlSpinner> createState() => _RlSpinnerState();
}

class _RlSpinnerState extends State<RlSpinner> {
  int _lastReported = -1;

  void _onChanged(int index) {
    if (index == _lastReported) return;
    _lastReported = index;
    // The click is what makes a wheel feel mechanical rather than like a list.
    AppHaptics.selection();
    widget.onSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.itemExtent * RlSpinner.visibleRows,
      child: ListWheelScrollView.useDelegate(
        controller: widget.controller,
        itemExtent: widget.itemExtent,
        // Not the default: without it a wheel comes to rest between two items.
        physics: const FixedExtentScrollPhysics(),
        // Shallow curvature: a barrel that is too round reads as a toy.
        diameterRatio: 1.6,
        overAndUnderCenterOpacity: 0.35,
        onSelectedItemChanged: _onChanged,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: widget.column.labels.length,
          builder: (BuildContext context, int index) {
            final Widget label = Text(
              widget.column.labels[index],
              style: RlSpinner._labelStyle(context),
              maxLines: 1,
            );
            final String? detail = widget.column.details?[index];
            return Align(
              alignment: widget.column.alignment,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: detail == null
                    ? label
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          label,
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            detail,
                            style: AppTypography.numeric(
                              size: 16,
                              color: context.palette.inkMuted,
                              weight: FontWeight.w500,
                            ),
                            maxLines: 1,
                          ),
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The band marking the selected row, drawn behind the wheels so it spans all
/// the columns as one continuous rule.
class _SelectionBand extends StatelessWidget {
  const _SelectionBand({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Center(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: palette.accent.withValues(alpha: 0.07),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.sm)),
          border: Border(
            top: BorderSide(color: palette.accent.withValues(alpha: 0.35)),
            bottom: BorderSide(color: palette.accent.withValues(alpha: 0.35)),
          ),
        ),
      ),
    );
  }
}

/// Opens a spinner sheet and returns the selected index per column, or null if
/// it was dismissed.
///
/// [columnsBuilder] is called with the current selection every time a wheel
/// moves, so a column can depend on another — days in a month, for instance.
///
/// [blockedLabel] names what is wrong with a selection that can't be confirmed;
/// the button goes dead and says so. Null when the selection is fine.
Future<List<int>?> showRlSpinnerSheet({
  required BuildContext context,
  required String title,
  required List<int> initialIndices,
  required List<RlSpinnerColumn> Function(List<int> selected) columnsBuilder,
  required String confirmLabel,
  String? Function(List<int> selected)? blockedLabel,
}) {
  return showRlSheet<List<int>>(
    context: context,
    builder: (BuildContext sheetContext) => _SpinnerSheet(
      title: title,
      initialIndices: initialIndices,
      columnsBuilder: columnsBuilder,
      confirmLabel: confirmLabel,
      blockedLabel: blockedLabel,
    ),
  );
}

class _SpinnerSheet extends StatefulWidget {
  const _SpinnerSheet({
    required this.title,
    required this.initialIndices,
    required this.columnsBuilder,
    required this.confirmLabel,
    required this.blockedLabel,
  });

  final String title;
  final List<int> initialIndices;
  final List<RlSpinnerColumn> Function(List<int> selected) columnsBuilder;
  final String confirmLabel;
  final String? Function(List<int> selected)? blockedLabel;

  @override
  State<_SpinnerSheet> createState() => _SpinnerSheetState();
}

class _SpinnerSheetState extends State<_SpinnerSheet> {
  late final List<int> _selected = List<int>.of(widget.initialIndices);
  late final List<FixedExtentScrollController> _controllers =
      <FixedExtentScrollController>[
        for (final int index in _selected)
          FixedExtentScrollController(initialItem: index),
      ];

  @override
  void dispose() {
    for (final FixedExtentScrollController controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onColumnChanged(int column, int index) {
    setState(() => _selected[column] = index);

    // A dependent column may have shrunk under the current selection — 31
    // January to February, say. Pull it back into range rather than returning
    // an impossible value.
    final List<RlSpinnerColumn> columns = widget.columnsBuilder(_selected);
    for (int i = 0; i < columns.length; i++) {
      final int lastIndex = columns[i].labels.length - 1;
      if (_selected[i] > lastIndex) {
        _selected[i] = lastIndex;
        _controllers[i].animateToItem(
          lastIndex,
          duration: AppDurations.quick,
          curve: Curves.easeOut,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<RlSpinnerColumn> columns = widget.columnsBuilder(_selected);
    final String? blocked = widget.blockedLabel?.call(_selected);
    final double extent = columns.any((RlSpinnerColumn c) => c.details != null)
        ? MediaQuery.textScalerOf(context).scale(RlSpinner.detailedExtent)
        : RlSpinner.defaultExtent;

    return RlSheet(
      title: widget.title,
      children: <Widget>[
        if (columns.any((RlSpinnerColumn c) => c.heading != null))
          Row(
            children: <Widget>[
              for (final RlSpinnerColumn column in columns)
                Expanded(
                  flex: column.flex,
                  child: Text(
                    column.heading ?? '',
                    textAlign: TextAlign.center,
                    style: context.typography.titleMedium?.copyWith(
                      color: context.palette.inkMuted,
                    ),
                  ),
                ),
            ],
          ),
        SizedBox(
          height: extent * RlSpinner.visibleRows,
          child: Stack(
            children: <Widget>[
              Positioned.fill(child: _SelectionBand(height: extent)),
              Row(
                children: <Widget>[
                  for (int i = 0; i < columns.length; i++)
                    Expanded(
                      flex: columns[i].flex,
                      child: _Column(
                        column: columns[i],
                        controller: _controllers[i],
                        itemExtent: extent,
                        onSelected: (int index) => _onColumnChanged(i, index),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        RlButton(
          label: blocked ?? widget.confirmLabel,
          onPressed: blocked != null
              ? null
              : () => Navigator.of(context).pop(_selected),
        ),
      ],
    );
  }
}

/// A wheel plus its fixed unit suffix, so the suffix doesn't scroll with the
/// values.
class _Column extends StatelessWidget {
  const _Column({
    required this.column,
    required this.controller,
    required this.itemExtent,
    required this.onSelected,
  });

  final RlSpinnerColumn column;
  final FixedExtentScrollController controller;
  final double itemExtent;
  final ValueChanged<int> onSelected;

  /// Width of the widest label, so a suffixed wheel is only as wide as the
  /// values it shows.
  ///
  /// Given the whole column, the wheel takes everything the suffix doesn't and
  /// — right-aligned — parks its digits against that suffix at the far edge,
  /// which is what pushed "5 ft 10 in" into the right of each half. Sized to
  /// its content, the value and its unit centre together as one pair.
  double _labelWidth(BuildContext context) {
    final TextStyle style = RlSpinner._labelStyle(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final int longest = column.labels.fold<int>(
      0,
      (int width, String label) => label.length > width ? label.length : width,
    );

    double widest = 0;
    for (final String label in column.labels) {
      // Only the longest strings can win, and laying out a hundred years of
      // labels on every scroll tick is not free.
      if (label.length < longest) continue;
      final TextPainter painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    // The wheel's items carry their own horizontal padding.
    return widest + AppSpacing.sm * 2;
  }

  @override
  Widget build(BuildContext context) {
    final Widget wheel = RlSpinner(
      column: column,
      controller: controller,
      itemExtent: itemExtent,
      onSelected: onSelected,
    );

    if (column.suffix == null) return wheel;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Flexible(
          child: SizedBox(width: _labelWidth(context), child: wheel),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          column.suffix!,
          style: context.typography.labelMedium?.copyWith(
            color: context.palette.inkMuted,
          ),
        ),
      ],
    );
  }
}
