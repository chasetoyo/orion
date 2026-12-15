import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_glyph.dart';
import 'rl_icon_button.dart';

/// The header of every pushed screen.
///
/// Not a title bar. A round glass back button and any actions float on the
/// top row, and the title sits beneath them as the page's own large heading,
/// with an optional context line above it ("Ridgeline Raceway · Sat 12 Sep").
/// It never scrolls away: the heading is how a driver knows which drill-down
/// they are in, and on these screens it is short enough to keep.
class RlAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RlAppBar({
    required this.title,
    this.eyebrow,
    this.actions = const <Widget>[],
    this.showBackButton = false,
    this.onBack,
    this.showTitle = true,
    super.key,
  });

  final String title;

  /// A muted line above the title — where this screen sits, not decoration.
  final String? eyebrow;

  /// Trailing controls on the top row, beside where the back button sits.
  final List<Widget> actions;

  final bool showBackButton;
  final VoidCallback? onBack;

  /// Off for screens whose content opens with a heading of its own — the
  /// track detail's hero, a lap's big time — so the name isn't said twice.
  /// The title still labels the route for accessibility.
  final bool showTitle;

  static const double _row = 52;
  static const double _titleBlock = 46;
  static const double _eyebrowBlock = 19;

  @override
  Size get preferredSize => Size.fromHeight(
    _row +
        (showTitle ? _titleBlock : 0) +
        (showTitle && eyebrow != null ? _eyebrowBlock : 0),
  );

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool hasRow = showBackButton || actions.isNotEmpty;

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            height: _row,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: !hasRow
                  ? const SizedBox.shrink()
                  : Row(
                      children: <Widget>[
                        if (showBackButton)
                          RlIconButton(
                            icon: RlGlyph(
                              RlGlyphs.chevronLeft,
                              color: palette.ink,
                              strokeWidth: 2.2,
                            ),
                            semanticLabel: MaterialLocalizations.of(
                              context,
                            ).backButtonTooltip,
                            onPressed: onBack ?? Navigator.of(context).maybePop,
                          ),
                        // With no large title below, the title moves up between
                        // the buttons — for screens whose content needs the
                        // height, like a map with its controls.
                        if (showTitle)
                          const Spacer()
                        else
                          Expanded(
                            child: Text(
                              eyebrow ?? title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.typography.titleMedium,
                            ),
                          ),
                        for (int i = 0; i < actions.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: AppSpacing.sm),
                          actions[i],
                        ],
                      ],
                    ),
            ),
          ),
          if (showTitle)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.md,
                AppSpacing.page,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (eyebrow != null)
                    SizedBox(
                      height: _eyebrowBlock,
                      child: Text(
                        eyebrow!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.typography.bodySmall?.copyWith(
                          fontSize: 14,
                          color: palette.inkMuted,
                        ),
                      ),
                    ),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.typography.headlineLarge,
                    ),
                  ),
                ],
              ),
            )
          else
            Semantics(header: true, label: title, child: const SizedBox()),
        ],
      ),
    );
  }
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
