import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_glyph.dart';
import '../../../../widgets/rl_list_row.dart';

/// A selectable row inside a settings picker sheet.
class SettingsChoiceRow extends StatelessWidget {
  const SettingsChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
    super.key,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlListRow(
      label: label,
      subtitle: subtitle,
      onTap: onTap,
      // A tick on the chosen row and nothing on the others — a choice, not a
      // set of switches.
      trailing: selected
          ? RlGlyph(RlGlyphs.check, size: 18, color: palette.accent)
          : null,
      showChevron: false,
    );
  }
}
