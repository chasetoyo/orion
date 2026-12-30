import 'package:material_ui/material_ui.dart';

import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import 'rl_app_bar.dart';

/// A back button beside a page's name. For the pages a session summary opens, where the figures
/// are the headline and the title only says which page this is.
class RlTitleBar extends StatelessWidget implements PreferredSizeWidget {
  const RlTitleBar({
    required this.title,
    this.actions = const <Widget>[],
    super.key,
  });

  final String title;
  final List<Widget> actions;

  RlAppBar get _bar => RlAppBar(
    title: title,
    showTitle: false,
    showBackButton: true,
    actions: actions,
    content: _Title(title),
  );

  @override
  Size get preferredSize => _bar.preferredSize;

  @override
  Widget build(BuildContext context) => _bar;
}

class _Title extends StatelessWidget {
  const _Title(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        // The bar already announces the title as the page's heading.
        child: ExcludeSemantics(
          child: Text(
            title,
            style: context.typography.titleLarge?.copyWith(fontSize: 18),
          ),
        ),
      ),
    );
  }
}
