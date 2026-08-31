import 'package:flutter/material.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../application/layout_draft.dart';
import '../../application/track_editor_target.dart';
import 'track_editor_marks.dart';

/// Where the driver is, and the two ways out of it.
///
/// The title is a caption, not a control. Back is the way to the previous
/// step and the step's own button is the way to the next one, which between
/// them reach every step in both directions — a third way to move, hidden
/// under the title, was a menu for a journey that is two arrows long.
/// Restart, in the opposite corner, throws away this step's work and nothing
/// else.
class TrackEditorHeader extends StatelessWidget {
  const TrackEditorHeader({
    required this.step,
    required this.target,
    required this.canRestart,
    required this.onBack,
    required this.onRestart,
    super.key,
  });

  final TrackEditorStep step;
  final TrackEditorTarget target;
  final bool canRestart;
  final VoidCallback onBack;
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
                      child: _Title(step: step, target: target),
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

/// The step number over its name.
class _Title extends StatelessWidget {
  const _Title({required this.step, required this.target});

  final TrackEditorStep step;
  final TrackEditorTarget target;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;

    return Padding(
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
          Text(
            stepTitle(step, target, strings),
            style: context.typography.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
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
