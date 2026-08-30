import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/layout_draft.dart';
import '../../application/track_editor_target.dart';
import 'track_editor_marks.dart';

/// Where the driver is, and the two ways out of it.
///
/// The title is a button rather than a caption. A wizard that only goes
/// forwards would fight the draft's whole design — nothing a step places is
/// thrown away by leaving it — so the step number and name double as the way
/// into the step list, and the chevron under them says so. Restart, in the
/// opposite corner, throws away this step's work and nothing else.
class TrackEditorHeader extends StatelessWidget {
  const TrackEditorHeader({
    required this.step,
    required this.target,
    required this.canRestart,
    required this.onBack,
    required this.onOpenSteps,
    required this.onRestart,
    super.key,
  });

  final TrackEditorStep step;
  final TrackEditorTarget target;
  final bool canRestart;
  final VoidCallback onBack;
  final VoidCallback onOpenSteps;
  final VoidCallback onRestart;

  /// The band the header occupies below the safe area, so the map can lift its
  /// own controls clear of it.
  static const double reservedHeight = 62 + AppSpacing.sm + 3 + AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.md,
          AppSpacing.gutter,
          0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surface.withValues(alpha: 0.96),
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.xl),
                ),
                border: Border.all(color: palette.hairline),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
                    RlIconButton.plain(
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: palette.ink,
                      ),
                      semanticLabel: strings.actionBack,
                      onPressed: onBack,
                    ),
                    Expanded(
                      child: _Title(
                        step: step,
                        target: target,
                        onPressed: onOpenSteps,
                      ),
                    ),
                    RlIconButton(
                      icon: Icon(
                        Icons.restart_alt_rounded,
                        size: 19,
                        color: canRestart ? palette.ink : palette.inkFaint,
                      ),
                      semanticLabel: strings.trackEditorRestart,
                      onPressed: canRestart ? onRestart : null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _Progress(step: step),
          ],
        ),
      ),
    );
  }
}

/// The step number over its name, and the affordance that says both are a
/// button.
class _Title extends StatelessWidget {
  const _Title({
    required this.step,
    required this.target,
    required this.onPressed,
  });

  final TrackEditorStep step;
  final TrackEditorTarget target;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return RlPressable(
      onPressed: onPressed,
      semanticLabel: strings.trackEditorStepsOpen,
      highlightRadius: AppRadii.lg,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              strings
                  .trackEditorStepOf(step.number, TrackEditorStep.count)
                  .toUpperCase(),
              style: context.typography.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Flexible(
                  child: Text(
                    stepTitle(step, target, strings),
                    style: context.typography.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: palette.inkMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Five ticks, one per step. Says how much is left without spending a line of
/// copy on it, and moves under the finger as the driver works.
class _Progress extends StatelessWidget {
  const _Progress({required this.step});

  final TrackEditorStep step;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    return Semantics(
      container: true,
      label: strings.trackEditorStepsProgress(
        step.number,
        TrackEditorStep.count,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        child: Row(
          children: <Widget>[
            for (final TrackEditorStep candidate in TrackEditorStep.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: AnimatedContainer(
                    duration: AppDurations.quick,
                    curve: AppCurves.standard,
                    height: 3,
                    decoration: BoxDecoration(
                      color: candidate.index <= step.index
                          ? palette.accent
                          : palette.hairline,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadii.xs),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
