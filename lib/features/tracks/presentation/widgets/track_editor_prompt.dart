import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_motion.dart';
import '../../application/layout_draft.dart';
import '../../application/track_editor_controller.dart';
import 'track_editor_marks.dart';

/// What the next tap does, and the way on from it.
///
/// One card at the bottom of the map, in the half of the screen a thumb
/// reaches, leaving the part being drawn on uncovered. It replaced a dock of
/// four modal tools: a driver placing a start line in a paddock is answering
/// one question, and a row of icons that all look tappable is three more.
class TrackEditorPrompt extends StatelessWidget {
  const TrackEditorPrompt({
    required this.editor,
    required this.onNext,
    required this.onSameAsStart,
    required this.onPlaceFinish,
    required this.onDeleteSelected,
    required this.onDeselect,
    super.key,
  });

  final TrackEditorState editor;

  final VoidCallback onNext;

  /// Step 2's primary: no finish line is the finish line, for every circuit
  /// that ends where it began. Advances without placing anything.
  final VoidCallback onSameAsStart;

  /// Step 2's secondary, for point-to-point stages and hill climbs. Arms the
  /// map so the next two taps draw a finish line.
  final VoidCallback onPlaceFinish;

  final VoidCallback onDeleteSelected;
  final VoidCallback onDeselect;

  /// What the prompt covers at its tallest, so the map can lift its own
  /// controls and its attribution clear of it.
  static const double reservedHeight = 132 + AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final MarkRef? selection = editor.draft.selection;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          0,
          AppSpacing.gutter,
          AppSpacing.md,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface.withValues(alpha: 0.96),
            borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xxl)),
            border: Border.all(
              color: selection == null ? palette.hairline : palette.accent,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: RlSwap(
              child: selection == null
                  ? _Placing(
                      key: const ValueKey<String>('placing'),
                      editor: editor,
                      onNext: onNext,
                      onSameAsStart: onSameAsStart,
                      onPlaceFinish: onPlaceFinish,
                    )
                  : _Selected(
                      key: const ValueKey<String>('selected'),
                      markRef: selection,
                      onDelete: onDeleteSelected,
                      onDone: onDeselect,
                      strings: strings,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The hint, and whatever this step offers as a way on.
class _Placing extends StatelessWidget {
  const _Placing({
    required this.editor,
    required this.onNext,
    required this.onSameAsStart,
    required this.onPlaceFinish,
    super.key,
  });

  final TrackEditorState editor;
  final VoidCallback onNext;
  final VoidCallback onSameAsStart;
  final VoidCallback onPlaceFinish;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    // Step 2 is the only one with a choice to make rather than a line to
    // place, and the common answer is the primary: a circuit driver should
    // never have to think about a finish line at all.
    final bool offersSameAsStart =
        editor.step == TrackEditorStep.finish && !editor.isPlacingFinish;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.touch_app_outlined, size: 18, color: palette.accent),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                _hint(editor, strings),
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (offersSameAsStart)
          // Two halves of one question, so they get the same half of the row.
          // Sizing the secondary to its own label made the pair read as a
          // button with an afterthought beside it, and the shorter label is
          // not the lesser answer.
          Row(
            children: <Widget>[
              Expanded(
                child: RlButton(
                  label: strings.trackEditorPlaceFinish,
                  variant: RlButtonVariant.secondary,
                  size: RlButtonSize.compact,
                  onPressed: onPlaceFinish,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: RlButton(
                  label: strings.trackEditorSameAsStart,
                  size: RlButtonSize.compact,
                  onPressed: onSameAsStart,
                ),
              ),
            ],
          )
        else
          RlButton(
            label: strings.trackEditorNext,
            size: RlButtonSize.compact,
            onPressed: editor.canAdvance ? onNext : null,
          ),
      ],
    );
  }

  /// What the next tap does, in the terms of the current step and whether a
  /// line is half-placed. This is the whole reason a driver can tell a two-tap
  /// step from a one-tap one without trying it.
  String _hint(TrackEditorState editor, AppStrings strings) {
    final LayoutDraft draft = editor.draft;
    final bool pending = draft.pendingPost != null;

    return switch (editor.step) {
      TrackEditorStep.start when pending => strings.trackEditorHintStartSecond,
      TrackEditorStep.start when draft.startLine != null =>
        strings.trackEditorHintStartPlaced,
      TrackEditorStep.start => strings.trackEditorHintStartFirst,

      TrackEditorStep.finish when pending =>
        strings.trackEditorHintFinishSecond,
      TrackEditorStep.finish when draft.finishLine != null =>
        strings.trackEditorHintFinishPlaced,
      TrackEditorStep.finish when editor.finishArmed =>
        strings.trackEditorHintFinishFirst,
      TrackEditorStep.finish => strings.trackEditorHintFinishChoice,

      TrackEditorStep.sectors when pending =>
        strings.trackEditorHintSectorSecond,
      TrackEditorStep.sectors when draft.splitLines.isNotEmpty =>
        strings.trackEditorHintSectorsPlaced(draft.splitLines.length),
      TrackEditorStep.sectors => strings.trackEditorHintSectorFirst,

      // The two panel steps cover this card entirely; the switch still has to
      // name them.
      TrackEditorStep.details ||
      TrackEditorStep.review => strings.trackEditorSelectHint,
    };
  }
}

/// What can be done to the mark under the finger.
///
/// The mark is already selected by the time this appears, so the actions
/// belong here at full size rather than behind a list row.
class _Selected extends StatelessWidget {
  const _Selected({
    required this.markRef,
    required this.onDelete,
    required this.onDone,
    required this.strings,
    super.key,
  });

  final MarkRef markRef;
  final VoidCallback onDelete;
  final VoidCallback onDone;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.adjust_rounded, size: 18, color: palette.accent),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                markLabel(markRef, strings),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: RlButton(
                // The short label: the mark it applies to is named above it,
                // and "Delete mark" beside "Split 3" says the noun twice.
                label: strings.trackEditorDeleteMarkShort,
                variant: RlButtonVariant.danger,
                size: RlButtonSize.compact,
                icon: Icons.delete_outline_rounded,
                onPressed: onDelete,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: RlButton(
                label: strings.actionDone,
                variant: RlButtonVariant.secondary,
                size: RlButtonSize.compact,
                onPressed: onDone,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
