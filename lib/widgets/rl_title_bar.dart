import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_app_bar.dart';

/// A back button beside a page's name and what it is about: "Pace" over "High
/// Plains Raceway". For the pages a session summary opens, where the figures
/// are the headline and the title only says which page this is.
class RlTitleBar extends StatelessWidget implements PreferredSizeWidget {
  const RlTitleBar({
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  RlAppBar get _bar => RlAppBar(
    title: title,
    showTitle: false,
    showBackButton: true,
    actions: actions,
    content: _Titles(title: title, subtitle: subtitle),
  );

  @override
  Size get preferredSize => _bar.preferredSize;

  @override
  Widget build(BuildContext context) => _bar;
}

class _Titles extends StatelessWidget {
  const _Titles({required this.title, required this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      // Shrinks as one block, so the two lines keep their proportion.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // The bar already announces the title as the page's heading.
            ExcludeSemantics(
              child: Text(
                title,
                style: context.typography.titleLarge?.copyWith(fontSize: 18),
              ),
            ),
            if (subtitle case final String subtitle)
              Text(subtitle, style: context.typography.bodySmall),
          ],
        ),
      ),
    );
  }
}
