import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../services/session_replay/replay_masks.dart';
import 'rl_button.dart';
import 'rl_glyph.dart';

enum RlNoticeTone { error, info, success }

/// Inline message strip.
///
/// Errors are shown in place — beneath the form that produced them — rather
/// than in an alert. Nothing about an error is worth interrupting for.
class RlNotice extends StatelessWidget {
  const RlNotice({
    required this.message,
    this.tone = RlNoticeTone.error,
    this.actionLabel,
    this.onAction,
    this.inlineActionLabel,
    this.onInlineAction,
    this.isBusy = false,
    super.key,
  });

  /// A one-word action at the end of the message line — "Allow" — for a
  /// notice whose fix is a single tap rather than a button's worth.
  final String? inlineActionLabel;
  final VoidCallback? onInlineAction;

  final String message;
  final RlNoticeTone tone;

  /// An optional way out of whatever the notice is reporting. Both this and
  /// [onAction] must be set for the button to appear — a notice that explains
  /// a problem the user can fix should let them fix it from where they read
  /// about it, rather than sending them looking.
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Swaps the action for a spinner while it is running.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color ink = switch (tone) {
      RlNoticeTone.error => palette.errorInk,
      RlNoticeTone.info => palette.accent,
      RlNoticeTone.success => palette.linkUp,
    };
    final Color wash = switch (tone) {
      RlNoticeTone.error => palette.errorWash,
      RlNoticeTone.info => palette.accent.withValues(alpha: 0.10),
      RlNoticeTone.success => palette.linkUp.withValues(alpha: 0.12),
    };
    final RlGlyphs glyph = switch (tone) {
      RlNoticeTone.success => RlGlyphs.check,
      _ => RlGlyphs.info,
    };

    final Widget text = Text(
      message,
      style: context.typography.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.4,
        color: ink,
      ),
    );

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md + AppSpacing.xxs,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: wash,
          borderRadius: const BorderRadius.all(
            Radius.circular(AppRadii.lg + 2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: RlGlyph(glyph, size: 18, color: ink),
                ),
                const SizedBox(width: AppSpacing.sm + AppSpacing.xxs),
                Expanded(
                  // What went wrong is what a recording is watched for. The
                  // other tones can name an email address.
                  child: tone == RlNoticeTone.error
                      ? ShownInReplay(child: text)
                      : text,
                ),
                if (inlineActionLabel != null &&
                    onInlineAction != null) ...<Widget>[
                  const SizedBox(width: AppSpacing.sm),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onInlineAction,
                    child: Text(
                      inlineActionLabel!,
                      style: context.typography.bodyMedium?.copyWith(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Padding(
                // Lines the button up under the message rather than under the
                // icon.
                padding: const EdgeInsets.only(
                  left: 18 + AppSpacing.sm + AppSpacing.xxs,
                ),
                child: RlButton(
                  label: actionLabel!,
                  onPressed: onAction,
                  isBusy: isBusy,
                  variant: RlButtonVariant.secondary,
                  size: RlButtonSize.compact,
                  expand: false,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
