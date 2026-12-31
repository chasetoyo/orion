import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../services/session_replay/replay_masks.dart';
import 'rl_glass.dart';
import 'rl_glyph.dart';

/// One entry in [RlTabBar].
@immutable
class RlTabItem {
  const RlTabItem({required this.label, required this.glyph});

  final String label;
  final RlGlyphs glyph;
}

/// The bottom tab bar.
///
/// A floating glass capsule inset from the screen edges, not a
/// [NavigationBar] or [BottomNavigationBar] docked to the bottom edge.
/// Content scrolls underneath it. The active tab is marked by a soft pill of
/// accent wash behind its icon and label, not an indicator bar.
class RlTabBar extends StatelessWidget {
  const RlTabBar({
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    super.key,
  });

  final List<RlTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// Height of the floating capsule itself, before the bottom safe-area
  /// inset it pads itself by below.
  static const double height = 64;

  /// Total space the bar occupies at the foot of the screen, safe-area
  /// inset included. The shell floats this bar over the body rather than
  /// docking it, so a scrolling screen must add this much clearance itself
  /// or its last row ends up hidden beneath the capsule.
  static double reservedHeight(BuildContext context) =>
      height + _bottomGap(context);

  /// Clear of the home indicator where there is one, and never flush with
  /// the screen edge where there isn't.
  static double _bottomGap(BuildContext context) =>
      math.max(AppSpacing.page, MediaQuery.paddingOf(context).bottom);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        _bottomGap(context),
      ),
      child: SizedBox(
        height: height,
        child: RlGlass(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: _Tabs(
              items: items,
              currentIndex: currentIndex,
              onSelected: onSelected,
            ),
          ),
        ),
      ),
    );
  }
}

/// The row of tabs with one selection pill under it that slides to whichever
/// is current, rather than each tab fading its own wash in and out. The pill
/// travelling is what shows where you went.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  });

  final List<RlTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  static const double _gap = AppSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    // Reduce Motion asks for things to stop moving, so the pill jumps.
    final Duration duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppDurations.standard;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int count = items.length;
        final double width =
            (constraints.maxWidth - _gap * (count - 1)) / count;
        final int selected = currentIndex.clamp(0, count - 1);

        return Stack(
          children: <Widget>[
            AnimatedPositioned(
              duration: duration,
              curve: AppCurves.standard,
              top: 0,
              bottom: 0,
              left: selected * (width + _gap),
              width: width,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.selectedWash,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
            Row(
              children: <Widget>[
                for (int i = 0; i < count; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: _gap),
                  Expanded(
                    child: _Tab(
                      item: items[i],
                      selected: i == currentIndex,
                      onTap: () => onSelected(i),
                    ),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.item, required this.selected, required this.onTap});

  final RlTabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color tint = selected ? palette.accent : palette.inkMuted;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          // Only on an actual change. Ticking when the user taps the tab they
          // are already on is noise, and it is a common mis-tap.
          if (!selected) AppHaptics.selection();
          onTap();
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            // Eased with the pill so the colour change lands as it arrives.
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: tint),
              duration: AppDurations.standard,
              curve: AppCurves.standard,
              builder: (BuildContext context, Color? color, Widget? _) =>
                  RlGlyph(item.glyph, size: 22, color: color ?? tint),
            ),
            const SizedBox(height: AppSpacing.xxs + 1),
            AnimatedDefaultTextStyle(
              duration: AppDurations.standard,
              curve: AppCurves.standard,
              style:
                  context.typography.labelMedium?.copyWith(
                    color: tint,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ) ??
                  const TextStyle(),
              child: ShownInReplay(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
