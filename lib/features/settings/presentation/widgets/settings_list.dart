import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../widgets/rl_list_row.dart';
import '../../../../widgets/rl_page_width.dart';

/// The body every settings page shares: a readable column of ruled rows.
///
/// The rhythm lives here rather than in each page because it is one decision,
/// not five — the hub and the pages under it are the same list seen at
/// different depths, and a gap that differs between them reads as a mistake.
class SettingsList extends StatelessWidget {
  const SettingsList({
    required this.children,
    this.header,
    this.footer,
    super.key,
  });

  /// Sits above the first row with a gap rather than a rule beneath it — it is
  /// not a setting, and ruling it would fold it into the list.
  final Widget? header;

  /// The rows. A divider goes between each pair; the caller supplies neither
  /// the first nor the last.
  final List<Widget> children;

  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return RlPageWidth(
      child: ListView(
        // The top matches the gap RlSectionHeader reserves, so a page that opens
        // on a card starts level with one that opens on a label.
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.section,
          AppSpacing.page,
          AppSpacing.sm,
        ),
        children: <Widget>[
          if (header != null) ...<Widget>[
            header!,
            const SizedBox(height: AppSpacing.xl),
          ],
          RlGroup(children: children),
          if (footer != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xxl),
            footer!,
          ],
        ],
      ),
    );
  }
}
