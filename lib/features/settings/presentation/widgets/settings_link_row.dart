import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/rl_list_row.dart';

/// A row that leaves the app rather than navigating within it.
class SettingsLinkRow extends StatelessWidget {
  const SettingsLinkRow({
    required this.label,
    required this.icon,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return RlListRow(
      label: label,
      icon: icon,
      onTap: onTap,
      trailing: Icon(
        Icons.open_in_new_rounded,
        size: 16,
        color: palette.inkFaint,
      ),
    );
  }
}
