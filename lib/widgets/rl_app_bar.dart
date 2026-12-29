import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_glyph.dart';
import 'rl_icon_button.dart';

/// The header of every pushed screen.
///
/// Not a title bar. One row: the back button on the left, the page's large
/// heading beside it, and any actions on the right. Nothing sits above the
/// title, so the heading is never pushed down by the controls around it. An
/// optional context line sits above the heading ("Ridgeline Raceway · Sat 12
/// Sep"). It never scrolls away: the heading is how a driver knows which
/// drill-down they are in, and on these screens it is short enough to keep.
class RlAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RlAppBar({
    required this.title,
    this.eyebrow,
    this.actions = const <Widget>[],
    this.showBackButton = false,
    this.onBack,
    this.showTitle = true,
    this.centre,
    this.content,
    super.key,
  });

  final String title;

  /// A muted line above the title: where this screen sits, not decoration.
  final String? eyebrow;

  /// Trailing controls, on the title's own row.
  final List<Widget> actions;

  final bool showBackButton;
  final VoidCallback? onBack;

  /// Off for screens whose content opens with a visual of its own, such as a
  /// lap's map. The row then carries only the controls and a centred label
  /// ([eyebrow], else [title]), so the name is still on the same line as the
  /// back button. The title also labels the route for accessibility.
  final bool showTitle;

  /// Takes the centred label's place when [showTitle] is off, for a header
  /// whose name is itself a control.
  final Widget? centre;

  /// Like [centre], but given the whole width between the back button and the
  /// actions, for a header made of controls.
  final Widget? content;

  static const double _row = 52;
  static const double _titleLine = 31;
  static const double _eyebrowBlock = 19;

  /// Space above the row. Tight on purpose: the back button and the title
  /// share this row and centre on each other, so extra air here only pushes
  /// the whole screen down.
  static const double _top = AppSpacing.sm;

  bool get _hasControls => showBackButton || actions.isNotEmpty;

  @override
  Size get preferredSize => showTitle
      ? Size.fromHeight(
          _top +
              math.max(
                _hasControls ? RlIconButton.extent : 0,
                _titleLine + (eyebrow != null ? _eyebrowBlock : 0),
              ),
        )
      : Size.fromHeight(_hasControls ? _row : 0);

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    final Widget backButton = RlIconButton(
      icon: RlGlyph(RlGlyphs.chevronLeft, color: palette.ink, strokeWidth: 2.2),
      semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onBack ?? Navigator.of(context).maybePop,
    );

    final Widget trailing = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < actions.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          actions[i],
        ],
      ],
    );

    if (!showTitle) {
      return SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (_hasControls)
              SizedBox(
                height: _row,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    0,
                  ),
                  child: Row(
                    children: <Widget>[
                      if (showBackButton) backButton,
                      Expanded(
                        child:
                            content ??
                            _Fit(
                              alignment: Alignment.center,
                              child:
                                  centre ??
                                  Text(
                                    eyebrow ?? title,
                                    style: context.typography.titleMedium,
                                  ),
                            ),
                      ),
                      trailing,
                    ],
                  ),
                ),
              ),
            Semantics(header: true, label: title, child: const SizedBox()),
          ],
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          showBackButton ? AppSpacing.md : AppSpacing.page,
          _top,
          actions.isEmpty ? AppSpacing.page : AppSpacing.md,
          0,
        ),
        child: Row(
          children: <Widget>[
            if (showBackButton) ...<Widget>[
              backButton,
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                // Centred on the row so the title lines up with the back
                // button rather than hanging from the top of the row.
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (eyebrow != null)
                    SizedBox(
                      height: _eyebrowBlock,
                      child: _Fit(
                        child: Text(
                          eyebrow!,
                          style: context.typography.bodySmall?.copyWith(
                            fontSize: 14,
                            color: palette.inkMuted,
                          ),
                        ),
                      ),
                    ),
                  Semantics(
                    header: true,
                    child: _Fit(
                      child: Text(
                        title,
                        style: context.typography.headlineLarge,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (actions.isNotEmpty) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              trailing,
            ],
          ],
        ),
      ),
    );
  }
}

/// One line of text that shrinks to fit instead of being cut off.
class _Fit extends StatelessWidget {
  const _Fit({required this.child, this.alignment = Alignment.centerLeft});

  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);
}

/// A text action for [RlAppBar.actions] — "Save" on an editor.
class RlAppBarTextAction extends StatelessWidget {
  const RlAppBarTextAction({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: context.typography.titleMedium?.copyWith(
                  fontSize: 17,
                  color: onPressed == null ? palette.inkFaint : palette.accent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
