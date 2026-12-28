import 'package:material_ui/material_ui.dart';

import 'rl_list_row.dart';

/// A labelled switch.
///
/// Material's [SwitchListTile] is a [ListTile], which this codebase does not
/// use in feature code. The whole row is the target rather than the thumb
/// alone: a 40-pixel switch at the far edge of a settings page is a poor thing
/// to ask a thumb to find.
class RlSwitchRow extends StatelessWidget {
  const RlSwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
    super.key,
  });

  final String label;

  /// Muted second line, for a setting whose name does not explain it.
  final String? subtitle;

  final IconData? icon;

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // An [RlListRow] underneath, so a switch in a settings group has the same
    // inset, height, type and divider as the choice rows beside it.
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: RlListRow(
          label: label,
          subtitle: subtitle,
          icon: icon,
          onTap: () => onChanged(!value),
          // Excluded from semantics: the row already announces itself as a
          // toggle, and a nested one would read the setting out twice.
          trailing: ExcludeSemantics(
            child: Switch.adaptive(value: value, onChanged: onChanged),
          ),
        ),
      ),
    );
  }
}
