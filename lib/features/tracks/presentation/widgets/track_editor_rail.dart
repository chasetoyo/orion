import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/layout_draft.dart';

/// The editor's tool picker, and the list of what each tool has placed.
///
/// Collapsed it is a strip of icons down one edge, so the map keeps the screen.
/// Expanded it names each tool and lists the active one's marks — which is the
/// only way to reach a mark that has been panned off screen, and therefore the
/// only way to delete one.
class TrackEditorRail extends StatelessWidget {
  const TrackEditorRail({
    required this.draft,
    required this.tool,
    required this.isExpanded,
    required this.onToolChanged,
    required this.onMarkSelected,
    required this.onToggleExpanded,
    required this.onDeleteSelected,
    super.key,
  });

  final LayoutDraft draft;
  final TrackEditorTool tool;
  final bool isExpanded;
  final ValueChanged<TrackEditorTool> onToolChanged;
  final ValueChanged<MarkRef> onMarkSelected;
  final VoidCallback onToggleExpanded;
  final VoidCallback onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: AnimatedSize(
          duration: AppDurations.quick,
          curve: AppCurves.standard,
          alignment: Alignment.topLeft,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadii.lg),
              ),
              border: Border.all(color: palette.hairline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  RlIconButton.plain(
                    icon: Icon(
                      isExpanded
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      color: palette.inkMuted,
                    ),
                    semanticLabel: isExpanded
                        ? strings.trackEditorRailCollapse
                        : strings.trackEditorRailExpand,
                    onPressed: onToggleExpanded,
                  ),
                  for (final TrackEditorTool candidate
                      in TrackEditorTool.values)
                    _ToolRow(
                      tool: candidate,
                      draft: draft,
                      isActive: candidate == tool,
                      isExpanded: isExpanded,
                      onPressed: () => onToolChanged(candidate),
                    ),
                  if (isExpanded)
                    for (final MarkRef ref in draft.marksFor(tool))
                      _MarkRow(
                        markRef: ref,
                        isSelected: _isSelected(ref),
                        onPressed: () => onMarkSelected(ref),
                        onDelete: onDeleteSelected,
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The rail names whole marks; selection resolves to a post. A line counts as
  /// selected when either of its posts is, or the row for the line the driver
  /// is dragging would look unselected.
  bool _isSelected(MarkRef ref) {
    final MarkRef? selection = draft.selection;
    if (selection == null) return false;
    return selection.kind == ref.kind && selection.index == ref.index;
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({
    required this.tool,
    required this.draft,
    required this.isActive,
    required this.isExpanded,
    required this.onPressed,
  });

  final TrackEditorTool tool;
  final LayoutDraft draft;
  final bool isActive;
  final bool isExpanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final Color tint = isActive ? palette.accent : palette.inkMuted;

    final Widget button = RlIconButton.plain(
      icon: Icon(_icon, color: tint),
      semanticLabel: _label(strings),
      onPressed: onPressed,
    );

    if (!isExpanded) return button;

    return RlPressable(
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IgnorePointer(child: button),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _label(strings),
                  style: context.typography.labelMedium?.copyWith(color: tint),
                ),
                if (_count(strings) case final String count)
                  Text(
                    count,
                    style: context.typography.labelSmall?.copyWith(
                      color: palette.inkFaint,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData get _icon => switch (tool) {
    TrackEditorTool.start => Icons.flag_outlined,
    TrackEditorTool.finish => Icons.sports_score_rounded,
    TrackEditorTool.sectors => Icons.timer_outlined,
    TrackEditorTool.corners => Icons.turn_right_rounded,
  };

  String _label(AppStrings strings) => switch (tool) {
    TrackEditorTool.start => strings.trackEditorToolStart,
    TrackEditorTool.finish => strings.trackEditorToolFinish,
    TrackEditorTool.sectors => strings.trackEditorToolSectors,
    TrackEditorTool.corners => strings.trackEditorToolCorners,
  };

  /// Start and finish have at most one mark each, so a count under them would
  /// only ever say "1".
  String? _count(AppStrings strings) => switch (tool) {
    TrackEditorTool.start || TrackEditorTool.finish => null,
    TrackEditorTool.sectors => strings.trackEditorSectorCount(
      draft.splitLines.length,
    ),
    TrackEditorTool.corners => strings.trackEditorCornerCount(
      draft.corners.length,
    ),
  };
}

class _MarkRow extends StatelessWidget {
  const _MarkRow({
    required this.markRef,
    required this.isSelected,
    required this.onPressed,
    required this.onDelete,
  });

  final MarkRef markRef;
  final bool isSelected;
  final VoidCallback onPressed;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return RlPressable(
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              _label(strings),
              style: context.typography.bodySmall?.copyWith(
                color: isSelected ? palette.accent : palette.ink,
              ),
            ),
            // Only the selected mark offers a delete: a row of bins next to
            // forty apexes is a mis-tap waiting to happen.
            if (isSelected)
              RlIconButton.plain(
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: palette.danger,
                ),
                semanticLabel: strings.trackEditorDeleteMark,
                onPressed: onDelete,
              ),
          ],
        ),
      ),
    );
  }

  String _label(AppStrings strings) => switch (markRef.kind) {
    MarkKind.start => strings.trackEditorMarkStart,
    MarkKind.finish => strings.trackEditorMarkFinish,
    MarkKind.split => strings.trackEditorMarkSplit(markRef.index + 1),
    MarkKind.corner => strings.trackEditorMarkCorner(markRef.index + 1),
  };
}
