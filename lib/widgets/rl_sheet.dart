import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_button.dart';
import 'rl_list_row.dart';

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

/// One titled group of controls inside an [RlSheet].
///
/// Use it instead of a bare [RlSectionHeader] when a sheet holds more than one
/// group: the sheet rules a hairline between consecutive sections, and the
/// group keeps its label tied to its own controls rather than floating midway
/// between two sets.
class RlSheetSection extends StatelessWidget {
  const RlSheetSection({
    required this.label,
    required this.children,
    super.key,
  });

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RlSectionHeader(
          label: label,
          // The gap above belongs to the divider; the label sits close to what
          // it names, which is what makes the grouping read.
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        ...children,
      ],
    );
  }
}

/// Standard chrome for sheet contents: grabber, title, optional body copy and
/// a stacked action column.
class RlSheet extends StatelessWidget {
  const RlSheet({
    required this.title,
    required this.children,
    this.actions = const <Widget>[],
    this.message,
    this.icon,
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
    IconData? icon,
  }) {
    return showRlSheet<bool>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: title,
        message: message,
        icon: icon ?? (isDestructive ? Icons.delete_outlined : null),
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
            variant: RlButtonVariant.secondary,
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
        ],
      ),
    );
  }

  final String title;
  final String? message;

  /// Shown above the title, centered. Marks what the sheet is about before
  /// the title names it — a destructive confirm, a device, a status.
  final IconData? icon;

  /// Sheet body. Usually actions, sometimes a form or a list.
  final List<Widget> children;

  /// Buttons pinned below the body, outside the scroll.
  ///
  /// A short sheet can put its buttons in [children] and be done. A sheet whose
  /// body can grow — a filter list gaining a sort option, a picker with a long
  /// catalogue — has to put them here instead, or "Show results" ends up below
  /// the fold on a small screen and the sheet looks like it has no way out.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    // The route wraps the sheet in `SafeArea(bottom: false)`, so nothing has
    // accounted for the gesture bar or the Android navigation buttons yet — the
    // last action used to sit under them. The keyboard inset stacks on top,
    // because a raised sheet still owes its content the same breathing room.
    //
    // The system inset is already a band of empty space, though, so a full gap
    // stacked on top of it left the last button floating well clear of the
    // bottom. It counts towards the gap rather than adding to it, with a floor
    // for the devices that have no inset at all.
    final MediaQueryData media = MediaQuery.of(context);
    final double bottomInset = media.padding.bottom + media.viewInsets.bottom;
    final double bottomPadding = math.max(
      AppSpacing.lg,
      AppSpacing.sm + bottomInset,
    );

    // A section header brings its own top padding, which is the gap; adding one
    // here as well would double it for the sheets that open with a group.
    final bool startsWithHeader =
        children.isNotEmpty && children.first is RlSectionHeader;

    // A filter sheet stacks groups that have nothing to do with each other —
    // sort, then dates, then types — and a label alone left them reading as one
    // long list. The rule between consecutive groups is drawn here rather than
    // at each call site, so no sheet can forget one or draw two.
    final List<Widget> body = <Widget>[];
    for (final Widget child in children) {
      if (child is RlSheetSection && body.isNotEmpty) {
        body.add(Divider(color: palette.hairline, height: AppSpacing.xxl));
      }
      body.add(child);
    }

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
        bottom: bottomPadding,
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
          if (icon != null) ...<Widget>[
            Center(child: Icon(icon, size: 30, color: palette.ink)),
            const SizedBox(height: AppSpacing.md),
          ],
          Center(
            child: Text(
              title,
              style: context.typography.titleLarge,
              textAlign: TextAlign.center,
            ),
          ),
          if (message != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Center(
              child: Text(
                message!,
                style: context.typography.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if (!startsWithHeader) const SizedBox(height: AppSpacing.lg),
          // Flexible, not a bare spread: a sheet with more rows than fit — a
          // channel picker, a long filter list — used to overflow its column
          // and paint the debug stripes rather than scroll. The outer column
          // still sizes to its content, so a two-button confirmation stays
          // exactly as short as it was.
          Flexible(
            child: SingleChildScrollView(
              child: RlRowDensity(
                dense: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: body,
                ),
              ),
            ),
          ),
          if (actions.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            ...actions,
          ],
        ],
      ),
    );
  }
}
