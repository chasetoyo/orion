import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../widgets/rl_pressable.dart';

/// "12 followers · 8 following", each opening its list where there is one to
/// open. Another driver's lists are their own business, so theirs are figures
/// and no more.
class SocialFigures extends StatelessWidget {
  const SocialFigures({
    required this.followers,
    required this.following,
    this.onFollowers,
    this.onFollowing,
    super.key,
  });

  /// Null until known.
  final int? followers;
  final int? following;
  final VoidCallback? onFollowers;
  final VoidCallback? onFollowing;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    // Stacks at the largest text sizes.
    return Wrap(
      spacing: AppSpacing.xl,
      children: <Widget>[
        _Figure(
          value: followers,
          label: strings.profileFollowers(followers ?? 0),
          onTap: onFollowers,
        ),
        _Figure(
          value: following,
          label: strings.profileFollowing,
          onTap: onFollowing,
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label, this.onTap});

  static const double _target = 44;

  final int? value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Widget figure = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          value == null ? '–' : '$value',
          style: AppTypography.numeric(
            size: 17,
            color: palette.ink,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: context.typography.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
      ],
    );
    return onTap == null
        ? figure
        : RlPressable(
            onPressed: onTap,
            darkenOnPress: false,
            semanticLabel: value == null ? label : '$value $label',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _target),
              child: Center(widthFactor: 1, heightFactor: 1, child: figure),
            ),
          );
  }
}
