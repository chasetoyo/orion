import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/strings_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/generated/app_strings.dart';
import '../../../../services/api/models/api_driver.dart';
import '../../../../widgets/rl_button.dart';
import '../../../../widgets/rl_sheet.dart';
import '../../application/drivers.dart';

/// Follows a driver, or stops. What it says is where things stand.
class FollowButton extends ConsumerWidget {
  const FollowButton({required this.driver, this.expand = false, super.key});

  final ApiDriver driver;

  /// The whole width, on the driver's own page.
  final bool expand;

  Future<void> _unfollow(
    BuildContext context,
    WidgetRef ref,
    ApiDriver driver,
  ) async {
    final AppStrings strings = context.strings;
    // Following a public profile again is one tap. A private one has to agree.
    if (driver.following == FollowState.following && driver.isPrivate) {
      final bool? sure = await RlSheet.confirm(
        context: context,
        title: strings.driverUnfollowTitle(driver.displayName),
        message: strings.driverUnfollowBody,
        confirmLabel: strings.driverUnfollow,
        cancelLabel: strings.actionCancel,
      );
      if (sure != true || !context.mounted) return;
    }
    await ref.read(driverActionsProvider(driver.id).notifier).unfollow();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final ApiDriver driver =
        ref.watch(
          driversProvider.select(
            (Map<String, ApiDriver> all) => all[this.driver.id],
          ),
        ) ??
        this.driver;
    final bool busy = ref.watch(
      driverActionsProvider(
        driver.id,
      ).select((DriverActionState s) => s.isBusy),
    );
    final bool none = driver.following == FollowState.none;
    return RlButton(
      label: switch (driver.following) {
        FollowState.following => strings.driverFollowing,
        FollowState.requested => strings.driverRequested,
        FollowState.none when driver.followsYou == FollowState.following =>
          strings.driverFollowBack,
        FollowState.none => strings.driverFollow,
      },
      variant: none ? RlButtonVariant.primary : RlButtonVariant.secondary,
      size: RlButtonSize.compact,
      expand: expand,
      isBusy: busy,
      onPressed: none
          ? () => ref.read(driverActionsProvider(driver.id).notifier).follow()
          : () => _unfollow(context, ref, driver),
    );
  }
}

/// The answer to a follow request.
class RequestButtons extends ConsumerWidget {
  const RequestButtons({required this.driverId, super.key});

  final String driverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final bool busy = ref.watch(
      driverActionsProvider(driverId).select((DriverActionState s) => s.isBusy),
    );
    final DriverActions actions = ref.read(
      driverActionsProvider(driverId).notifier,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RlButton(
          label: strings.driverDecline,
          variant: RlButtonVariant.quiet,
          size: RlButtonSize.compact,
          expand: false,
          onPressed: busy ? null : actions.decline,
        ),
        const SizedBox(width: AppSpacing.xs),
        RlButton(
          label: strings.driverAccept,
          size: RlButtonSize.compact,
          expand: false,
          isBusy: busy,
          onPressed: actions.accept,
        ),
      ],
    );
  }
}
