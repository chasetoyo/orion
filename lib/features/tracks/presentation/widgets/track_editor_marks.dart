import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/layout_draft.dart';

/// Naming for tools and marks, in one place.
///
/// The dock, the marks sheet and the selection strip all have to call a split
/// "Split 3", and three copies of the same switch is three chances for them to
/// disagree about it.

IconData toolIcon(TrackEditorTool tool) => switch (tool) {
  TrackEditorTool.start => Icons.flag_outlined,
  TrackEditorTool.finish => Icons.sports_score_rounded,
  TrackEditorTool.sectors => Icons.timer_outlined,
  TrackEditorTool.corners => Icons.turn_right_rounded,
};

String toolLabel(TrackEditorTool tool, AppStrings strings) => switch (tool) {
  TrackEditorTool.start => strings.trackEditorToolStart,
  TrackEditorTool.finish => strings.trackEditorToolFinish,
  TrackEditorTool.sectors => strings.trackEditorToolSectors,
  TrackEditorTool.corners => strings.trackEditorToolCorners,
};

/// What the tool has placed, in a phrase. Start and finish have at most one
/// mark each, so a count under them would only ever say "1".
String toolSummary(
  TrackEditorTool tool,
  LayoutDraft draft,
  AppStrings strings,
) => switch (tool) {
  TrackEditorTool.start =>
    draft.startLine == null
        ? strings.trackEditorStartMissing
        : strings.trackEditorStartPlaced,
  TrackEditorTool.finish =>
    draft.finishLine == null
        ? strings.trackEditorFinishMissing
        : strings.trackEditorFinishPlaced,
  TrackEditorTool.sectors => strings.trackEditorSectorCount(
    draft.splitLines.length,
  ),
  TrackEditorTool.corners => strings.trackEditorCornerCount(
    draft.corners.length,
  ),
};

String markLabel(MarkRef markRef, AppStrings strings) => switch (markRef.kind) {
  MarkKind.start => strings.trackEditorMarkStart,
  MarkKind.finish => strings.trackEditorMarkFinish,
  MarkKind.split => strings.trackEditorMarkSplit(markRef.index + 1),
  MarkKind.corner => strings.trackEditorMarkCorner(markRef.index + 1),
};

/// The list of what the active tool has placed.
///
/// A sheet rather than the rail's expanded column. The rail put rows a few
/// millimetres wide over the map and made the mark you were reading for sit
/// behind them; a sheet gets the full width, full-size rows and the standard
/// way out.
Future<MarkRef?> showTrackEditorMarks({
  required BuildContext context,
  required LayoutDraft draft,
  required TrackEditorTool tool,
}) {
  return showRlSheet<MarkRef>(
    context: context,
    builder: (BuildContext sheetContext) {
      final AppStrings strings = sheetContext.strings;
      final List<MarkRef> marks = draft.marksFor(tool);

      return RlSheet(
        title: strings.trackEditorMarksTitle,
        message: toolSummary(tool, draft, strings),
        icon: toolIcon(tool),
        actions: <Widget>[
          RlButton(
            label: strings.actionDone,
            variant: RlButtonVariant.secondary,
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
        ],
        children: <Widget>[
          if (marks.isEmpty)
            _Empty(message: strings.trackEditorMarksEmpty)
          else
            for (final MarkRef markRef in marks)
              RlListRow(
                icon: toolIcon(tool),
                label: markLabel(markRef, strings),
                onTap: () => Navigator.of(sheetContext).pop(markRef),
              ),
        ],
      );
    },
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Text(
        message,
        style: context.typography.bodyMedium?.copyWith(
          color: context.palette.inkMuted,
        ),
      ),
    );
  }
}
