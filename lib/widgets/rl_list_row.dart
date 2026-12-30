import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_glyph.dart';
import 'rl_pressable.dart';

/// Tightens the rows below it.
///
/// A settings screen is a long scroll where generous rows read well; a sheet is
/// a short list taken in at a glance, and the screen's rhythm leaves it looking
/// gappy. Rows read the density from the tree instead of taking a flag, so a
/// sheet doesn't have to thread one through every row it happens to contain.
class RlRowDensity extends InheritedWidget {
  const RlRowDensity({required this.dense, required super.child, super.key});

  final bool dense;

  static bool isDense(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RlRowDensity>()?.dense ??
      false;

  @override
  bool updateShouldNotify(RlRowDensity oldWidget) => dense != oldWidget.dense;
}

/// A card of rows: a rounded surface with a hairline between each row.
///
/// The way every list of settings, facts or choices is set. Rows inside it
/// take the card's inner padding and draw no edge of their own; the card
/// draws the dividers, so the last row never ends on a stray rule.
class RlGroup extends StatelessWidget {
  const RlGroup({required this.children, this.color, super.key});

  final List<Widget> children;

  /// Overrides the surface, for a group that sits on a panel which is already
  /// the surface tone.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return _InGroup(
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
        child: ColoredBox(
          color: color ?? palette.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) Container(height: 1, color: palette.hairline),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Whether [context] sits inside a group, so a row knows to pad itself.
  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InGroup>() != null;
}

class _InGroup extends InheritedWidget {
  const _InGroup({required super.child});

  @override
  bool updateShouldNotify(_InGroup oldWidget) => false;
}

/// A settings/menu row: leading icon, label, optional value and trailing mark.
///
/// Replaces [ListTile], whose padding and typography don't match the rest of
/// the app.
class RlListRow extends StatelessWidget {
  const RlListRow({
    required this.label,
    this.icon,
    this.glyph,
    this.leading,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.tone,
    this.showChevron = true,
    this.labelColor,
    this.readOnly = false,
    super.key,
  });

  final String label;

  /// A row that only reports a value. Unlike a row whose [onTap] is null it is
  /// not dimmed, because nothing about it is unavailable.
  final bool readOnly;

  /// Overrides the label's colour, such as the accent on the current choice.
  final Color? labelColor;
  final IconData? icon;

  /// A drawn leading mark; preferred over [icon].
  final RlGlyphs? glyph;

  /// A leading picture of what the row names; preferred over [glyph].
  final Widget? leading;

  /// Whether a tappable row with no [trailing] ends in a chevron. Off for a
  /// row that acts in place — "Sign out" — rather than leading somewhere.
  final bool showChevron;

  /// Muted second line under the label, e.g. what a row leads to.
  final String? subtitle;

  /// Right-aligned secondary text, e.g. the current setting.
  final String? value;

  final Widget? trailing;
  final VoidCallback? onTap;

  /// Overrides the label colour — used for destructive rows.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color foreground = tone ?? palette.ink;
    final bool dense = RlRowDensity.isDense(context);
    final bool grouped = RlGroup.contains(context);

    final Widget content = Container(
      // 44pt is the smallest target Apple's HIG will sign off on. A row in
      // a card is a little taller so a two-line row and a one-line row sit
      // at the same height.
      constraints: BoxConstraints(minHeight: dense ? 44 : 56),
      // Outside a card the row has no inset of its own, so its label lines
      // up with the section header above it on the page gutter.
      padding: EdgeInsets.symmetric(
        horizontal: grouped ? AppSpacing.lg : 0,
        vertical: dense ? AppSpacing.sm : AppSpacing.sm + AppSpacing.xxs,
      ),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[
            leading!,
            const SizedBox(width: AppSpacing.md),
          ] else if (glyph != null) ...<Widget>[
            RlGlyph(glyph!, color: tone ?? palette.inkMuted),
            const SizedBox(width: AppSpacing.md),
          ] else if (icon != null) ...<Widget>[
            Icon(icon, size: 20, color: tone ?? palette.inkMuted),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: context.typography.bodyLarge?.copyWith(
                    color: labelColor ?? foreground,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle!,
                    style: context.typography.bodySmall?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (value != null) ...<Widget>[
            const SizedBox(width: AppSpacing.md),
            // Not a Flexible: beside the Expanded label it would claim half the
            // row and push the chevron inward.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: context.typography.bodyMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ),
          ],
          if (trailing != null) ...<Widget>[
            const SizedBox(width: AppSpacing.md),
            trailing!,
          ] else if (onTap != null && showChevron) ...<Widget>[
            const SizedBox(width: AppSpacing.md),
            RlGlyph(RlGlyphs.chevronRight, size: 16, color: palette.inkMuted),
          ],
        ],
      ),
    );

    if (readOnly) return content;
    return RlPressable(
      onPressed: onTap,
      scale: grouped ? 1 : 0.99,
      highlight: onTap == null ? null : palette.pressWash,
      highlightRadius: grouped ? 0 : AppRadii.xl,
      darkenOnPress: false,
      child: content,
    );
  }
}

/// One ordering in a filter sheet's sort list.
///
/// Selection works like a radio, with one addition: an ordering that has two
/// directions offers both from the same row, and tapping the row it is already
/// on flips it. Two rows for A–Z and Z–A look near-identical in a list and make
/// the reader compare labels character by character to tell them apart; one row
/// that reads back its current direction doesn't.
class RlSortRow extends StatelessWidget {
  const RlSortRow({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.reversible = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;

  /// Whether a second tap flips the direction. Drives the affordance, so a
  /// one-way ordering doesn't promise something it can't do.
  final bool reversible;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return RlListRow(
      label: label,
      icon: icon,
      tone: selected ? palette.accent : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Only on the selected row: elsewhere it would advertise a flip that
          // the first tap doesn't perform.
          if (selected && reversible) ...<Widget>[
            Icon(Icons.swap_vert_rounded, size: 18, color: palette.accent),
            const SizedBox(width: AppSpacing.sm),
          ],
          Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            size: 20,
            color: selected ? palette.accent : palette.inkFaint,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

/// The label over a group of rows — "Demographics", "Units".
class RlSectionHeader extends StatelessWidget {
  const RlSectionHeader({required this.label, this.padding, super.key});

  final String label;

  /// Overrides the gap the header reserves for itself. `RlSheetSection` sets
  /// it because a ruled group already owns the space above its label, and the
  /// default top padding on top of that reads as a hole.
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            AppSpacing.xs,
            RlRowDensity.isDense(context) ? AppSpacing.lg : AppSpacing.section,
            AppSpacing.xs,
            AppSpacing.sm + AppSpacing.xxs,
          ),
      child: Semantics(
        header: true,
        child: Text(label, style: context.typography.labelMedium),
      ),
    );
  }
}
