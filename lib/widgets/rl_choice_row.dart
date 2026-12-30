import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import 'rl_glyph.dart';
import 'rl_list_row.dart';

/// One option in a sheet of mutually exclusive choices: a row with a check on
/// the one that is picked, and no chevron, because tapping it decides rather
/// than going somewhere.
class RlChoiceRow extends StatelessWidget {
  const RlChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.leading,
    super.key,
  });

  final String label;
  final String? subtitle;

  /// A picture of the option, for choices easier to recognise than to name.
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlListRow(
      label: label,
      // The current choice is named in the accent, not only ticked.
      labelColor: selected ? palette.accent : null,
      subtitle: subtitle,
      leading: leading,
      onTap: onTap,
      showChevron: false,
      trailing: selected
          ? RlGlyph(RlGlyphs.check, size: 18, color: palette.accent)
          : null,
    );
  }
}
