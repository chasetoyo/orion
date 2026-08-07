import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_motion.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/layout_draft.dart';
import 'track_editor_marks.dart';

/// The editor's controls, along the bottom of the map.
///
/// This replaced a strip of bare icons down the left edge. Two things were
/// wrong with that: the tools were unlabelled squares a driver had to decode,
/// and the screen never said what the next tap would do — the copy for it
/// existed in the ARB and nothing rendered it. Both live here now, in the half
/// of the screen a thumb reaches, leaving the map itself uncovered.
class TrackEditorDock extends StatelessWidget {
  const TrackEditorDock({
    required this.draft,
    required this.tool,
    required this.onToolChanged,
    required this.onOpenMarks,
    required this.onDeleteSelected,
    required this.onDeselect,
    super.key,
  });

  final LayoutDraft draft;
  final TrackEditorTool tool;
  final ValueChanged<TrackEditorTool> onToolChanged;
  final VoidCallback onOpenMarks;
  final VoidCallback onDeleteSelected;
  final VoidCallback onDeselect;

  static const double _stripHeight = 56;
  static const double _toolsHeight = 66;
  static const double _marksHeight = 46;

  /// What the dock covers at its tallest, so the map can lift its own controls
  /// and its attribution clear of it. Derived rather than eyeballed: the parts
  /// are all fixed heights, and the marks row is the only optional one.
  static const double reservedHeight =
      _stripHeight +
      AppSpacing.sm +
      _toolsHeight +
      1 +
      _marksHeight +
      AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final MarkRef? selection = draft.selection;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          0,
          AppSpacing.gutter,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: _stripHeight,
              // The two states occupy the same band so the tools underneath
              // never shift: selecting a mark must not move the control you
              // were about to reach for.
              child: RlSwap(
                child: selection == null
                    ? _Hint(
                        key: const ValueKey<String>('hint'),
                        text: _hint(context.strings),
                      )
                    : _Selected(
                        key: const ValueKey<String>('selected'),
                        markRef: selection,
                        onDelete: onDeleteSelected,
                        onDone: onDeselect,
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surface.withValues(alpha: 0.96),
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.xl),
                ),
                border: Border.all(color: palette.hairline),
              ),
              child: AnimatedSize(
                duration: AppDurations.quick,
                curve: AppCurves.standard,
                alignment: Alignment.topCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      height: _toolsHeight,
                      child: Row(
                        children: <Widget>[
                          for (final TrackEditorTool candidate
                              in TrackEditorTool.values)
                            Expanded(
                              child: _Tool(
                                tool: candidate,
                                draft: draft,
                                isActive: candidate == tool,
                                onPressed: () => onToolChanged(candidate),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (draft.marksFor(tool).isNotEmpty) ...<Widget>[
                      Divider(color: palette.hairline, height: 1),
                      SizedBox(
                        height: _marksHeight,
                        child: _MarksRow(
                          draft: draft,
                          tool: tool,
                          onPressed: onOpenMarks,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What the next tap does, in the terms of the active tool and whether a line
  /// is half-placed. This is the whole reason a driver can tell a two-tap tool
  /// from a one-tap one without trying it.
  String _hint(AppStrings strings) {
    final bool pending = draft.pendingPost != null;
    return switch (tool) {
      TrackEditorTool.start when pending => strings.trackEditorHintStartSecond,
      TrackEditorTool.start when draft.startLine != null =>
        strings.trackEditorHintStartPlaced,
      TrackEditorTool.start => strings.trackEditorHintStartFirst,
      TrackEditorTool.finish when pending =>
        strings.trackEditorHintFinishSecond,
      TrackEditorTool.finish when draft.finishLine != null =>
        strings.trackEditorHintFinishPlaced,
      TrackEditorTool.finish => strings.trackEditorHintFinishFirst,
      TrackEditorTool.sectors when pending =>
        strings.trackEditorHintSectorSecond,
      TrackEditorTool.sectors => strings.trackEditorHintSectorFirst,
      TrackEditorTool.corners => strings.trackEditorHintCorners,
    };
  }
}

/// What the next tap will do.
class _Hint extends StatelessWidget {
  const _Hint({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Align(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface.withValues(alpha: 0.96),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
          border: Border.all(color: palette.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.touch_app_outlined, size: 18, color: palette.accent),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.labelMedium?.copyWith(
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What can be done to the mark under the finger.
///
/// Deleting used to mean expanding the rail, finding the row and hitting a
/// 20pt bin inside it. The mark is already selected by the time this appears,
/// so the actions belong next to the hint, at full size.
class _Selected extends StatelessWidget {
  const _Selected({
    required this.markRef,
    required this.onDelete,
    required this.onDone,
    super.key,
  });

  final MarkRef markRef;
  final VoidCallback onDelete;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface.withValues(alpha: 0.96),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        border: Border.all(color: palette.accent),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                markLabel(markRef, strings),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.labelLarge?.copyWith(
                  color: palette.ink,
                ),
              ),
            ),
            RlButton(
              // The short label: the mark it applies to is named to its left,
              // and "Delete mark" beside "Corner 7" says the noun twice on a
              // row that has to fit two buttons on a small phone.
              label: strings.trackEditorDeleteMarkShort,
              variant: RlButtonVariant.danger,
              size: RlButtonSize.compact,
              icon: Icons.delete_outline_rounded,
              expand: false,
              onPressed: onDelete,
            ),
            const SizedBox(width: AppSpacing.sm),
            RlButton(
              label: strings.actionDone,
              variant: RlButtonVariant.secondary,
              size: RlButtonSize.compact,
              expand: false,
              onPressed: onDone,
            ),
          ],
        ),
      ),
    );
  }
}

/// One of the four tools.
class _Tool extends StatelessWidget {
  const _Tool({
    required this.tool,
    required this.draft,
    required this.isActive,
    required this.onPressed,
  });

  final TrackEditorTool tool;
  final LayoutDraft draft;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;
    final Color tint = isActive ? palette.accent : palette.inkMuted;

    return RlPressable(
      onPressed: onPressed,
      semanticLabel: toolLabel(tool, strings),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              AnimatedContainer(
                duration: AppDurations.quick,
                curve: AppCurves.standard,
                width: 38,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isActive
                      ? palette.accent.withValues(alpha: 0.14)
                      : Colors.transparent,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadii.md),
                  ),
                ),
                child: Icon(toolIcon(tool), size: 20, color: tint),
              ),
              if (_badge(strings) case final String badge)
                PositionedDirectional(
                  top: -3,
                  end: -3,
                  child: _Badge(label: badge, isActive: isActive),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            toolLabel(tool, strings),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.labelSmall?.copyWith(
              color: tint,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// A count for the tools that place many, a tick for the two that place one.
  /// Nothing at all when the tool has placed nothing, so an untouched dock is
  /// four plain icons rather than four zeroes.
  String? _badge(AppStrings strings) => switch (tool) {
    TrackEditorTool.start => draft.startLine == null ? null : '✓',
    TrackEditorTool.finish => draft.finishLine == null ? null : '✓',
    TrackEditorTool.sectors =>
      draft.splitLines.isEmpty ? null : '${draft.splitLines.length}',
    TrackEditorTool.corners =>
      draft.corners.isEmpty ? null : '${draft.corners.length}',
  };
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.isActive});

  final String label;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      constraints: const BoxConstraints(minWidth: 17),
      height: 17,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      decoration: BoxDecoration(
        color: isActive ? palette.accent : palette.inkFaint,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
        // Against the dock's own surface, so the badge reads as sitting on the
        // icon rather than merging with it when the counts get to two digits.
        border: Border.all(color: palette.surface, width: 1.5),
      ),
      child: Text(
        label,
        style: context.typography.labelSmall?.copyWith(
          color: palette.onAccent,
          fontSize: 10,
          height: 1,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// The way into the list of what the active tool has placed.
class _MarksRow extends StatelessWidget {
  const _MarksRow({
    required this.draft,
    required this.tool,
    required this.onPressed,
  });

  final LayoutDraft draft;
  final TrackEditorTool tool;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return RlPressable(
      onPressed: onPressed,
      semanticLabel: strings.trackEditorMarksOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.format_list_bulleted_rounded,
              size: 18,
              color: palette.inkMuted,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                toolSummary(tool, draft, strings),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: palette.inkFaint,
            ),
          ],
        ),
      ),
    );
  }
}
