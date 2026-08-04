import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_button.dart';

/// Presents a bottom sheet.
///
/// **This app does not use dialogs.** Confirmations, pickers and detail
/// overlays all go through here — thumb-reachable, dismissible by drag, and
/// consistent. `showDialog` should not appear anywhere in `lib/`.
Future<T?> showRlSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: builder,
  );
}

/// Standard chrome for sheet contents: grabber, title, optional body copy and
/// a stacked action column.
class RlSheet extends StatelessWidget {
  const RlSheet({
    required this.title,
    required this.children,
    this.message,
    super.key,
  });

  /// Convenience for the most common shape — a question and two actions.
  ///
  /// Returns true when [confirmLabel] was tapped, null when dismissed.
  static Future<bool?> confirm({
    required BuildContext context,
    required String title,
    required String message,
    required String confirmLabel,
    required String cancelLabel,
    bool isDestructive = false,
  }) {
    return showRlSheet<bool>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: title,
        message: message,
        children: <Widget>[
          RlButton(
            label: confirmLabel,
            variant: isDestructive
                ? RlButtonVariant.danger
                : RlButtonVariant.primary,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
          const SizedBox(height: AppSpacing.md),
          RlButton(
            label: cancelLabel,
            variant: RlButtonVariant.ghost,
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
        ],
      ),
    );
  }

  final String title;
  final String? message;

  /// Sheet body. Usually actions, sometimes a form or a list.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
        border: Border.all(color: palette.hairline),
      ),
      padding: EdgeInsets.only(
        left: AppSpacing.gutter,
        right: AppSpacing.gutter,
        top: AppSpacing.md,
        bottom: AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: palette.hairline,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.sm),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(title, style: context.typography.titleLarge),
          if (message != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            Text(message!, style: context.typography.bodyMedium),
            const SizedBox(height: AppSpacing.lg),
          ],
          // Flexible, not a bare spread: a sheet with more rows than fit — a
          // channel picker, a long filter list — used to overflow its column
          // and paint the debug stripes rather than scroll. The outer column
          // still sizes to its content, so a two-button confirmation stays
          // exactly as short as it was.
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
