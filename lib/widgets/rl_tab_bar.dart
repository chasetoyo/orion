import 'package:flutter/material.dart';

import '../core/theme/app_haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';

/// One entry in [RlTabBar].
@immutable
class RlTabItem {
  const RlTabItem({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

/// The bottom tab bar.
///
/// Not [NavigationBar] or [BottomNavigationBar]: no pill indicator, no ripple,
/// no elevation. The active tab is marked by a short accent bar above it —
/// closer to a timing tower than to stock Material.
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

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: _Tab(
                    item: items[i],
                    selected: i == currentIndex,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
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
    final Color tint = selected ? palette.accent : palette.inkFaint;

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
            // Indicator sits above the icon and occupies space whether or not
            // it is visible, so nothing shifts on selection.
            AnimatedContainer(
              duration: AppDurations.quick,
              curve: AppCurves.standard,
              height: 2,
              width: selected ? 20 : 0,
              color: palette.accent,
            ),
            const SizedBox(height: AppSpacing.md),
            // The icon lifts and grows very slightly when its tab takes over.
            // Small enough to feel rather than watch.
            AnimatedScale(
              scale: selected ? 1.08 : 1,
              duration: AppDurations.quick,
              curve: AppCurves.settle,
              child: AnimatedSlide(
                offset: selected ? const Offset(0, -0.05) : Offset.zero,
                duration: AppDurations.quick,
                curve: AppCurves.standard,
                child: Icon(item.icon, size: 21, color: tint),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            AnimatedDefaultTextStyle(
              duration: AppDurations.quick,
              curve: AppCurves.standard,
              style:
                  context.typography.labelMedium?.copyWith(
                    color: tint,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ) ??
                  const TextStyle(),
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
