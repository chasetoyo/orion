import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_avatar.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_icon_button.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../../profile/application/profile_providers.dart';
import '../../../sharing/application/social_counts.dart';

/// The top of a tab: the driver's initials, the tab's name, and at most one
/// control.
///
/// The initials are the way into the menu — who you are is where your
/// profile, devices and settings live — so a tab carries no title bar.
class TabHeader extends StatelessWidget {
  const TabHeader({
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.page,
      AppSpacing.md,
      AppSpacing.md,
      0,
    ),
    super.key,
  });

  /// Overridden where the header sits inside a list that pads itself.
  final EdgeInsetsGeometry padding;

  final String title;

  /// Tall enough for the 44pt trailing control, so every tab's title lines up.
  static const double height = 44;

  /// A round glass control on the right — the filter on a list.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      // A fixed row: a trailing 44pt control used to make this row, and so the
      // title, sit lower on Tracks than on Sessions and Timer.
      child: SizedBox(
        height: height,
        child: Row(
          children: <Widget>[
            const _MenuAvatar(),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Semantics(
                header: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(title, style: context.typography.headlineLarge),
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// The filter control in a [TabHeader]: a glass disc with a dot when a
/// filter is narrowing the list, so a short list is never a mystery.
class TabFilterButton extends StatelessWidget {
  const TabFilterButton({
    required this.onPressed,
    required this.semanticLabel,
    this.active = false,
    super.key,
  });

  final VoidCallback? onPressed;
  final String semanticLabel;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Opacity(
      opacity: onPressed == null ? 0.4 : 1,
      child: Stack(
        children: <Widget>[
          RlIconButton(
            icon: RlGlyph(RlGlyphs.sliders, color: palette.ink),
            semanticLabel: semanticLabel,
            onPressed: onPressed,
          ),
          if (active)
            Positioned(
              top: 9,
              right: 9,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: palette.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Someone is waiting for an answer, further in.
class _WaitingDot extends StatelessWidget {
  const _WaitingDot();

  static const double _size = 11;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color: palette.accent,
        shape: BoxShape.circle,
        // Cut out of the photo, so it shows on any.
        border: Border.all(color: palette.canvas, width: 2),
      ),
    );
  }
}

class _MenuAvatar extends ConsumerWidget {
  const _MenuAvatar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? photoPath = ref.watch(localProfilePhotoProvider).valueOrNull;

    final int requests = ref.watch(waitingRequestsProvider);
    final String label = context.strings.menuTitle;

    return RlPressable(
      semanticLabel: requests == 0
          ? label
          : '$label, ${context.strings.menuRequestsSemantic(requests)}',
      scale: 0.94,
      onPressed: () => Scaffold.maybeOf(context)?.openDrawer(),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          RlAvatar(
            diameter: 36,
            path: photoPath,
            fallbackLabel: ref.watch(avatarLabelProvider),
          ),
          if (requests > 0)
            const Positioned(top: -1, right: -1, child: _WaitingDot()),
        ],
      ),
    );
  }
}
