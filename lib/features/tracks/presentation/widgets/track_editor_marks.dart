import 'package:flutter/material.dart';

import '../../../../l10n/generated/app_strings.dart';
import '../../application/layout_draft.dart';
import '../../application/track_editor_target.dart';

/// Naming for steps and marks, in one place.
///
/// The header, the review panel and the selection strip all have to call a
/// split "Split 3", and three copies of the same switch is three chances for
/// them to disagree about it.

IconData stepIcon(TrackEditorStep step) => switch (step) {
  TrackEditorStep.start => Icons.flag_outlined,
  TrackEditorStep.finish => Icons.sports_score_rounded,
  TrackEditorStep.sectors => Icons.timer_outlined,
  TrackEditorStep.details => Icons.edit_outlined,
  TrackEditorStep.review => Icons.check_circle_outline_rounded,
};

/// What the step is called at the top of the screen.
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

String markLabel(MarkRef markRef, AppStrings strings) => switch (markRef.kind) {
  MarkKind.start => strings.trackEditorMarkStart,
  MarkKind.finish => strings.trackEditorMarkFinish,
  MarkKind.split => strings.trackEditorMarkSplit(markRef.index + 1),
};
