import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_button.dart';

/// What a tab shows before it has any data.
///
/// A faint logo mark, a heading and one sentence — no illustration, no
/// oversized emoji.
class RlEmptyState extends StatelessWidget {
  const RlEmptyState({
    required this.title,
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    super.key,
  });

  final String title;
  final String message;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// A second way out, for the empty states that genuinely have two.
  ///
  /// Rendered as a ghost beneath the first, never beside it: two buttons of
  /// equal weight in the middle of an empty screen is a question, and an empty
  /// state should be an answer with a footnote.
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 30, color: palette.inkFaint),
              const SizedBox(height: AppSpacing.xl),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.typography.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.typography.bodyMedium,
            ),
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xl),
              RlButton(
                label: actionLabel!,
                onPressed: onAction,
                variant: RlButtonVariant.secondary,
                expand: false,
                size: RlButtonSize.compact,
              ),
            ],
            if (secondaryActionLabel != null &&
                onSecondaryAction != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              RlButton(
                label: secondaryActionLabel!,
                onPressed: onSecondaryAction,
                variant: RlButtonVariant.ghost,
                expand: false,
                size: RlButtonSize.compact,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
