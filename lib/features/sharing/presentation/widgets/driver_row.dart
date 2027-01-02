import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/result/app_failure.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/api/models/api_driver.dart';
import '../../../../widgets/rl_notice.dart';
import '../../../../widgets/rl_pressable.dart';
import '../../application/drivers.dart';
import 'driver_avatar.dart';

/// One driver in a list: who they are, and what can be done about them.
class DriverRow extends ConsumerWidget {
  const DriverRow({
    required this.driver,
    required this.trailing,
    this.onTap,
    super.key,
  });

  static const double _photo = 44;

  final ApiDriver driver;
  final Widget trailing;

  /// Null where there is no page to open, such as for a blocked driver.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ApiDriver driver =
        ref.watch(
          driversProvider.select(
            (Map<String, ApiDriver> all) => all[this.driver.id],
          ),
        ) ??
        this.driver;
    final AppFailure? failure = ref.watch(
      driverActionsProvider(driver.id).select((DriverActionState s) {
        return s.failure;
      }),
    );
    final Widget who = Row(
      children: <Widget>[
        DriverAvatar(driver: driver, diameter: _photo),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                driver.displayName,
                style: context.typography.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                context.strings.driverUsername(driver.username),
                style: context.typography.bodySmall?.copyWith(
                  color: context.palette.inkMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: onTap == null
                    ? who
                    : RlPressable(
                        onPressed: onTap,
                        scale: 0.99,
                        darkenOnPress: false,
                        child: who,
                      ),
              ),
              const SizedBox(width: AppSpacing.md),
              trailing,
            ],
          ),
          if (failure != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            RlNotice(message: failure.describe(context.strings)),
          ],
        ],
      ),
    );
  }
}
