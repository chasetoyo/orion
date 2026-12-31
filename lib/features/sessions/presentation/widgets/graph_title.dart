import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';

/// What a graph plots, over it, with its key at the other end when it has one.
class GraphTitle extends StatelessWidget {
  const GraphTitle(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.lg,
      children: <Widget>[
        Text(
          text,
          style: context.typography.labelMedium?.copyWith(
            color: context.palette.ink,
          ),
        ),
        ?trailing,
      ],
    ),
  );
}
