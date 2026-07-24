import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

enum RlNoticeTone { error, info, success }

/// Inline message strip.
///
/// Errors are shown in place — beneath the form that produced them — rather
/// than in an alert. Nothing about an error is worth interrupting for.
class RlNotice extends StatelessWidget {
  const RlNotice({
    required this.message,
    this.tone = RlNoticeTone.error,
    super.key,
  });

  final String message;
  final RlNoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color tint = switch (tone) {
      RlNoticeTone.error => palette.danger,
      RlNoticeTone.info => palette.accent,
      RlNoticeTone.success => palette.success,
    };
    final IconData icon = switch (tone) {
      RlNoticeTone.error => Icons.error_outline_rounded,
      RlNoticeTone.info => Icons.info_outline_rounded,
      RlNoticeTone.success => Icons.check_circle_outline_rounded,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.08),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
        // A single accent rule on the leading edge instead of a full border.
        border: Border(left: BorderSide(color: tint, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: tint),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: context.typography.bodySmall?.copyWith(color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}
