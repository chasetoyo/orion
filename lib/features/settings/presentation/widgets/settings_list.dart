import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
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
    final AppPalette palette = context.palette;

    return RlPageWidth(
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.lg,
        ),
        children: <Widget>[
          if (header != null) ...<Widget>[
            header!,
            const SizedBox(height: AppSpacing.xl),
          ],
          for (final (int index, Widget row) in children.indexed) ...<Widget>[
            // The divider carries the spacing instead of the rows: a taller row
            // would push its label off the vertical centre of its own icon,
            // where the gap between rows belongs between them.
            if (index > 0)
              Divider(color: palette.hairline, height: AppSpacing.xxl),
            row,
          ],
          if (footer != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xxl),
            footer!,
          ],
        ],
      ),
    );
  }
}
