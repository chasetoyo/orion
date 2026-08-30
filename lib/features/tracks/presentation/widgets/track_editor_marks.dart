import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/layout_draft.dart';
import '../../application/track_editor_controller.dart';
import '../../application/track_editor_target.dart';

/// Naming for steps and marks, in one place.
///
/// The header, the step list, the review panel and the selection strip all
/// have to call a split "Split 3", and four copies of the same switch is four
/// chances for them to disagree about it.

IconData stepIcon(TrackEditorStep step) => switch (step) {
  TrackEditorStep.start => Icons.flag_outlined,
  TrackEditorStep.finish => Icons.sports_score_rounded,
  TrackEditorStep.sectors => Icons.timer_outlined,
  TrackEditorStep.details => Icons.edit_outlined,
  TrackEditorStep.review => Icons.check_circle_outline_rounded,
};

/// What the step is called at the top of the screen and in the step list.
///
/// The details step is the only one whose name depends on what is being
/// authored: a new layout on someone else's circuit is not the driver naming
/// a track.
String stepTitle(
  TrackEditorStep step,
  TrackEditorTarget target,
  AppStrings strings,
) => switch (step) {
  TrackEditorStep.start => strings.trackEditorToolStart,
  TrackEditorStep.finish => strings.trackEditorToolFinish,
  TrackEditorStep.sectors => strings.trackEditorToolSectors,
  TrackEditorStep.details =>
    target.needsTrackName
        ? strings.trackEditorStepDetails
        : strings.trackEditorStepLayoutDetails,
  TrackEditorStep.review => strings.trackEditorStepReview,
};

/// What the step has to show for itself, in a few words.
///
/// The step list and the review panel read the same phrase, which is what
/// makes "Same as start" mean the same thing in both — a finish line nobody
/// placed, deliberately, rather than one still missing.
String? stepStatusLabel(
  TrackEditorState editor,
  TrackEditorStep step,
  AppStrings strings,
) => switch (step) {
  TrackEditorStep.start =>
    editor.draft.startLine == null ? null : strings.trackEditorPlaced,
  TrackEditorStep.finish =>
    editor.draft.finishLine == null
        ? (editor.draft.startLine == null
              ? null
              : strings.trackEditorSameAsStart)
        : strings.trackEditorPlaced,
  TrackEditorStep.sectors =>
    editor.draft.splitLines.isEmpty
        ? null
        : strings.trackEditorSectorCount(editor.draft.splitLines.length),
  TrackEditorStep.details =>
    editor.target.needsTrackName
        ? (editor.name.trim().isEmpty ? null : editor.name.trim())
        : (editor.layoutName.trim().isEmpty ? null : editor.layoutName.trim()),
  TrackEditorStep.review => null,
};

String markLabel(MarkRef markRef, AppStrings strings) => switch (markRef.kind) {
  MarkKind.start => strings.trackEditorMarkStart,
  MarkKind.finish => strings.trackEditorMarkFinish,
  MarkKind.split => strings.trackEditorMarkSplit(markRef.index + 1),
};

/// The five steps, with what each of them holds.
///
/// The way out of a one-way wizard. Every step is reachable from here at any
/// time and nothing placed is lost by going back, which is the whole reason
/// the flow can be a sequence at all — a driver who remembers a mis-placed
/// start line while marking splits does not have to start over.
Future<TrackEditorStep?> showTrackEditorSteps({
  required BuildContext context,
  required TrackEditorState editor,
}) {
  return showRlSheet<TrackEditorStep>(
    context: context,
    builder: (BuildContext sheetContext) {
      final AppStrings strings = sheetContext.strings;

      return RlSheet(
        title: strings.trackEditorStepsTitle,
        message: strings.trackEditorStepsBody,
        actions: <Widget>[
          RlButton(
            label: strings.actionDone,
            variant: RlButtonVariant.secondary,
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
        ],
        children: <Widget>[
          for (final TrackEditorStep step in TrackEditorStep.values)
            RlListRow(
              label: stepTitle(step, editor.target, strings),
              value: stepStatusLabel(editor, step, strings),
              trailing: _StepDot(
                step: step,
                isDone: step.index < editor.step.index,
                isCurrent: step == editor.step,
              ),
              onTap: () => Navigator.of(sheetContext).pop(step),
            ),
        ],
      );
    },
  );
}

/// A step's marker: a tick behind, the number ahead.
class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.step,
    required this.isDone,
    required this.isCurrent,
  });

  final TrackEditorStep step;
  final bool isDone;
  final bool isCurrent;

  static const double _size = 26;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool filled = isDone || isCurrent;

    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? palette.accent : palette.surfaceRaised,
        shape: BoxShape.circle,
        border: filled ? null : Border.all(color: palette.hairline),
      ),
      child: isDone
          ? Icon(Icons.check_rounded, size: 15, color: palette.onAccent)
          : Text(
              '${step.number}',
              style: context.typography.labelSmall?.copyWith(
                color: filled ? palette.onAccent : palette.inkMuted,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
    );
  }
}
