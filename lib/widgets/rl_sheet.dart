import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_button.dart';
import 'rl_glass.dart';
import 'rl_list_row.dart';

/// Sheets that are open, oldest first. Only the last one is ever drawn.
final List<ValueNotifier<bool>> _openSheets = <ValueNotifier<bool>>[];

/// Presents a bottom sheet.
///
/// **This app does not use dialogs.** Confirmations, pickers and detail
/// overlays all go through here — thumb-reachable, dismissible by drag, and
/// consistent. `showDialog` should not appear anywhere in `lib/`.
///
/// Sheets are a stack of visible size one. Opening a sheet from another sheet
/// hides the one beneath rather than layering on it, because the sheets are
/// translucent and a second one drawn over the first let its buttons show
/// through as smudges. The hidden sheet keeps its state and comes back when
/// the newer one closes, so a confirm that is cancelled returns to its details.
Future<T?> showRlSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool isScrollControlled = true,
}) {
  final bool coversAnother = _openSheets.isNotEmpty;
  if (coversAnother) _openSheets.last.value = true;
  final ValueNotifier<bool> hidden = ValueNotifier<bool>(false);
  _openSheets.add(hidden);

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    // The sheet beneath already dimmed the screen. A second scrim would darken
    // it twice.
    barrierColor: coversAnother
        ? Colors.transparent
        : Colors.black.withValues(alpha: 0.5),
    builder: (BuildContext sheetContext) => ValueListenableBuilder<bool>(
      valueListenable: hidden,
      builder: (BuildContext context, bool isHidden, Widget? child) =>
          Offstage(offstage: isHidden, child: child),
      child: builder(sheetContext),
    ),
  ).whenComplete(() {
    final bool wasTop = _openSheets.isNotEmpty && _openSheets.last == hidden;
    _openSheets.remove(hidden);
    hidden.dispose();
    if (wasTop && _openSheets.isNotEmpty) _openSheets.last.value = false;
  });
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

/// The actions of an overflow menu: plain rows with a hairline between.
///
/// Not an [RlGroup]: a filled card on the sheet's own surface read as shading
/// around each button. Undense, so the targets are as big as the page's rows.
class RlSheetMenu extends StatelessWidget {
  const RlSheetMenu({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return RlRowDensity(
      dense: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, color: context.palette.hairline),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// The bar at the top of a sheet that says it can be dragged away.
class RlSheetGrabber extends StatelessWidget {
  const RlSheetGrabber({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 5,
        decoration: BoxDecoration(
          color: context.palette.ink.withValues(alpha: 0.25),
          borderRadius: const BorderRadius.all(
            Radius.circular(AppRadii.xs + 1),
          ),
        ),
      ),
    );
  }
}

/// Standard chrome for sheet contents: grabber, title, optional body copy and
/// a stacked action column.
class RlSheet extends StatelessWidget {
  const RlSheet({
    required String this.title,
    required this.children,
    this.actions = const <Widget>[],
    this.message,
    super.key,
  }) : header = null;

  /// Opens with [header] in place of a centred title, for a sheet about one
  /// thing it can picture.
  const RlSheet.headed({
    required Widget this.header,
    required this.children,
    this.actions = const <Widget>[],
    super.key,
  }) : title = null,
       message = null;

  /// Convenience for the most common shape — a question and two actions.
  ///
  /// Returns true when [confirmLabel] was tapped, null when dismissed.
  static Future<bool?> confirm({
    required BuildContext context,
    required String title,
    required String? message,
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
          const SizedBox(height: AppSpacing.sm),
          RlButton(
            label: cancelLabel,
            variant: RlButtonVariant.quiet,
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
        ],
      ),
    );
  }

  final String? title;
  final Widget? header;
  final String? message;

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
        body.add(const SizedBox(height: AppSpacing.xl));
      }
      body.add(child);
    }

    return RlGlass(
      sheet: true,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.sheet),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.page,
          right: AppSpacing.page,
          top: AppSpacing.sm + AppSpacing.xxs,
          bottom: math.max(bottomPadding, AppSpacing.xxl - AppSpacing.xxs),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const RlSheetGrabber(),
            const SizedBox(height: AppSpacing.lg),
            // Full width, so the centred text centres in the sheet and not in
            // the width of its own longest line.
            header ??
                SizedBox(
                  width: double.infinity,
                  child: Semantics(
                    header: true,
                    child: Text(
                      title!,
                      textAlign: TextAlign.center,
                      style: context.typography.titleLarge?.copyWith(
                        fontSize: 22,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                ),
            if (message != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm - AppSpacing.xxs),
              SizedBox(
                width: double.infinity,
                child: Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: context.typography.bodyMedium,
                ),
              ),
            ],
            if (header != null)
              const SizedBox(height: AppSpacing.sm)
            else if (!startsWithHeader)
              const SizedBox(height: AppSpacing.lg),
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
      ),
    );
  }
}
