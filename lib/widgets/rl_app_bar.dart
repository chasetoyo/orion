import 'package:flutter/material.dart';

import '../core/localization/strings_context.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../l10n/generated/app_strings.dart';
import 'rl_icon_button.dart';

/// The title bar.
///
/// Transparent, no elevation, no Material tint — it sits on the page backdrop
/// with a hairline underneath. The leading slot holds a back affordance or
/// nothing; the trailing one, the way into Settings.
class RlAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RlAppBar({
    required this.title,
    this.eyebrow,
    this.actions = const <Widget>[],
    this.showBackButton = false,
    this.showSettingsButton = false,
    this.onBack,
    this.showHairline = true,
    super.key,
  });

  final String title;

  /// Small uppercase line above the title — screen context, not decoration.
  final String? eyebrow;

  final List<Widget> actions;

  final bool showBackButton;
  final VoidCallback? onBack;
  final bool showHairline;

  final bool showSettingsButton;

  static const double _height = 64;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final AppPalette palette = context.palette;

    // The settings button is unbordered like the leading icon, so when it's
    // the last thing in the row its own ~13pt of centring already reads as
    // the gutter — adding the full gutter on top of that pushed it noticeably
    // further from the edge than the leading icon sits from its own. Only the
    // bordered action boxes need the outer gutter to keep their edge off the
    // screen.
    final bool trailingIsUnborderedIcon = showSettingsButton && actions.isEmpty;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: showHairline
            ? Border(bottom: BorderSide(color: palette.hairline))
            : null,
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: _height,
          child: Padding(
            // The leading control is unbordered, so its icon's own 13pt of
            // centring already reads as the page gutter — the title only needs
            // an inset of its own on the screens that have no leading control
            // at all. The trailing controls are bordered boxes whose edge would
            // otherwise touch the screen.
            padding: EdgeInsets.only(
              left: showBackButton ? 0 : AppSpacing.gutter,
              right: trailingIsUnborderedIcon ? 0 : AppSpacing.gutter,
            ),
            child: Row(
              children: <Widget>[
                if (showBackButton) ...<Widget>[
                  RlIconButton(
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: palette.ink,
                    ),
                    bordered: false,
                    semanticLabel: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onPressed: onBack ?? Navigator.of(context).maybePop,
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (eyebrow != null)
                        Text(
                          eyebrow!.toUpperCase(),
                          style: context.typography.labelSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        title,
                        style: context.typography.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // Tight. Two bordered 44pt boxes with a wide gap between them
                // read as two separate controls that happen to share a corner;
                // at 4pt they read as one cluster, which is what they are.
                if (showSettingsButton) ...<Widget>[
                  RlIconButton(
                    icon: Icon(
                      Icons.settings_rounded,
                      size: 20,
                      color: palette.ink,
                    ),
                    bordered: false,
                    semanticLabel: strings.menuSettings,
                    onPressed: () =>
                        Navigator.of(context).push(SettingsScreen.route()),
                  ),
                ],
                for (final Widget action in actions) ...<Widget>[
                  const SizedBox(width: AppSpacing.xs),
                  action,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
